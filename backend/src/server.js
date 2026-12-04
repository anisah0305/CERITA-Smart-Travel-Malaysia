import 'dotenv/config';
import { createDestinationRouter } from './destination_routes.js';
import { createHotelRouter } from './hotel_routes.js';
import { createHotelBrowserRouter } from './hotel_browser_routes.js';
import { createSmartTripRouter } from './smart_trip_routes.js';
import express from 'express';
import cors from 'cors';
import rateLimit from 'express-rate-limit';
import mysql from 'mysql2/promise';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { createHash, createHmac, timingSafeEqual, randomInt } from 'node:crypto';
import nodemailer from 'nodemailer';
import {
  cleanName, cleanEmail, validName, validEmail,
  validPassword, parsePreferences,
} from './validators.js';

const jwtSecret = process.env.JWT_SECRET ?? '';
const resetCodeMinutes = 10;
const resetCodeCooldownSeconds = 60;
if (jwtSecret.length < 32 || jwtSecret.startsWith('REPLACE_WITH_')) {
  console.error('Set a unique JWT_SECRET (32+ characters) in backend/.env.');
  process.exit(1);
}

const port = Number(process.env.PORT || 4000);
const pool = mysql.createPool({
  host: process.env.MYSQL_HOST || '127.0.0.1',
  port: Number(process.env.MYSQL_PORT || 3306),
  user: process.env.MYSQL_USER || 'root',
  password: process.env.MYSQL_PASSWORD || '',
  database: process.env.MYSQL_DATABASE || 'smart_travel_v2',
  waitForConnections: true,
  connectionLimit: 8,
  decimalNumbers: true,
});
const app = express();
app.disable('x-powered-by');
// Allow localhost Flutter Web during development only.
// Restrict to your deployed website origin before production.
app.use(cors({
  origin: /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/,
  methods: ['GET', 'POST', 'PUT', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization'],
}));
app.use(express.json({ limit: '20kb' }));

const recoveryRateLimit = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 6,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  handler: (req, res) => {
    return res.status(429).json({
      error: 'Too many password-reset attempts. Please wait 15 minutes before trying again.',
    });
  },
});
const authRateLimit = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
});
const wrap = handler => (req, res, next) =>
  Promise.resolve(handler(req, res, next)).catch(next);
const fail = (res, status, message) => res.status(status).json({ error: message });
const userJson = user => ({
  id: user.id,
  name: user.name,
  email: user.email,
  role: user.role,
});
const sessionToken = user => jwt.sign(
  { id: user.id, role: user.role, sv: Number(user.session_version || 0) },
  jwtSecret,
  { algorithm: 'HS256', expiresIn: '7d' },
);
const query = async (sql, args = []) => (await pool.execute(sql, args))[0];

// Never put this private value into Flutter source code or the database.
// No admin sign-up is possible until a code is configured in backend/.env.
function validAdminInvite(submitted) {
  const secret = process.env.ADMIN_INVITE_CODE || '';
  if (secret.length < 24 || typeof submitted !== 'string') return false;
  const expected = createHash('sha256').update(secret).digest();
  const actual = createHash('sha256').update(submitted).digest();
  return timingSafeEqual(expected, actual);
}

// Separate failed admin invitation attempts from normal account logins.
// Only a keyed hash of the client IP is stored in MySQL, not the IP itself.
// Keep Express trust proxy disabled unless a trusted reverse proxy is configured.
async function checkAdminInvite(req, res) {
  const secret = process.env.ADMIN_INVITE_CODE || '';
  if (secret.length < 24) {
    fail(res, 403, 'Administrator registration is disabled.');
    return false;
  }

  const attemptKey = createHmac('sha256', jwtSecret)
    .update(req.ip || 'unknown')
    .digest('hex');
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    await connection.execute(
      'INSERT IGNORE INTO admin_invite_attempts(attempt_key,failures) VALUES (?,0)',
      [attemptKey],
    );
    const [[state]] = await connection.execute(
      `SELECT failures, (locked_until > NOW()) AS is_locked,
              (locked_until IS NOT NULL AND locked_until <= NOW()) AS expired
         FROM admin_invite_attempts WHERE attempt_key=? FOR UPDATE`,
      [attemptKey],
    );
    if (state.is_locked) {
      await connection.commit();
      fail(res, 429, 'Too many incorrect admin codes. Try again in 15 minutes.');
      return false;
    }
    if (validAdminInvite(req.body?.adminInviteCode)) {
      await connection.execute(
        'UPDATE admin_invite_attempts SET failures=0, locked_until=NULL WHERE attempt_key=?',
        [attemptKey],
      );
      await connection.commit();
      return true;
    }
    const failures = (state.expired ? 0 : Number(state.failures)) + 1;
    await connection.execute(
      `UPDATE admin_invite_attempts SET failures=?,
         locked_until=IF(? >= 3, DATE_ADD(NOW(), INTERVAL 15 MINUTE), NULL)
       WHERE attempt_key=?`,
      [Math.min(3, failures), failures, attemptKey],
    );
    await connection.commit();
    if (failures >= 3) {
      fail(res, 429, 'Too many incorrect admin codes. Try again in 15 minutes.');
    } else {
      fail(res, 403, 'Invalid admin invite code.');
    }
    return false;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

// Check the current database role, not a role claimed by the browser or JWT.
const requireAdmin = wrap(async (req, res, next) => {
  const [user] = await query('SELECT role FROM users WHERE id=?', [req.userId]);
  if (!user || user.role !== 'admin') {
    return fail(res, 403, 'Administrator access is required.');
  }
  next();
});

// Session version changes on reset. Tokens issued before a reset become invalid.
const requireAuth = wrap(async (req, res, next) => {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) {
    return fail(res, 401, 'Please log in first.');
  }
  let token;
  try {
    token = jwt.verify(header.slice(7), jwtSecret, { algorithms: ['HS256'] });
  } catch (_) {
    return fail(res, 401, 'Your session expired. Please log in again.');
  }
  const id = Number(token.id);
  if (!Number.isSafeInteger(id) || id <= 0) {
    return fail(res, 401, 'Invalid session.');
  }
  const [account] = await query(
    'SELECT session_version, reset_required FROM users WHERE id=?', [id],
  );
  if (!account || account.reset_required ||
      !Number.isSafeInteger(Number(token.sv)) ||
      Number(token.sv) !== Number(account.session_version)) {
    return fail(res, 401, 'Please sign in again or reset your password.');
  }
  req.userId = id;
  return next();
});

const mailSettings = {
  host: process.env.SMTP_HOST || '',
  port: Number(process.env.SMTP_PORT || 587),
  user: process.env.SMTP_USER || '',
  password: process.env.SMTP_PASSWORD || '',
  from: process.env.SMTP_FROM || '',
};
const emailConfigured = Boolean(mailSettings.host && mailSettings.user &&
  mailSettings.password && mailSettings.from);
const mailer = emailConfigured ? nodemailer.createTransport({
  host: mailSettings.host,
  port: mailSettings.port,
  secure: mailSettings.port === 465,
  auth: { user: mailSettings.user, pass: mailSettings.password },
}) : null;

function resetCodeHash(userId, code) {
  return createHmac('sha256', jwtSecret)
    .update(`${userId}:${code}`)
    .digest('hex');
}

app.get('/api/health', wrap(async (_req, res) => {
  await query('SELECT 1');
  res.json({ ok: true, service: 'Smart Travel Malaysia V2' });
}));

app.post('/api/auth/register', authRateLimit, wrap(async (req, res) => {
  const name = cleanName(req.body?.name);
  const email = cleanEmail(req.body?.email);
  const password = req.body?.password;
  const requestedRole = req.body?.role ?? 'traveler';
  if (!['traveler', 'user', 'admin'].includes(requestedRole)) {
    return fail(res, 400, 'Invalid registration role.');
  }
  const role = requestedRole === 'admin' ? 'admin' : 'traveler';
  if (!validName(name) || !validEmail(email) || !validPassword(password)) {
    return fail(res, 400,
      'Enter a valid name, email and password (8–72 characters, including a letter and number).');
  }
  if (role === 'admin' && !(await checkAdminInvite(req, res))) return;
  const hashed = await bcrypt.hash(password, 12);
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const [result] = await connection.execute(
      'INSERT INTO users(name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name, email, hashed, role],
    );
    if (role === 'traveler') {
      await connection.execute(
        'INSERT INTO preferences(user_id) VALUES (?)',
        [result.insertId],
      );
    }
    await connection.commit();
    const user = { id: result.insertId, name, email, role };
    return res.status(201).json({ user: userJson(user), token: sessionToken(user) });
  } catch (error) {
    await connection.rollback();
    if (error.code === 'ER_DUP_ENTRY') {
      return fail(res, 409, 'This email is already registered. Please log in.');
    }
    throw error;
  } finally {
    connection.release();
  }
}));

// Three wrong passwords trigger mandatory reset, not a temporary login lock.
app.post('/api/auth/login', authRateLimit, wrap(async (req, res) => {
  const email = cleanEmail(req.body?.email);
  const password = req.body?.password;
  if (!validEmail(email) || typeof password !== 'string') {
    return fail(res, 401, 'Invalid email or password.');
  }
  const [found] = await query('SELECT id FROM users WHERE email=?', [email]);
  if (!found) return fail(res, 401, 'Invalid email or password.');
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    // Serialize login attempts and resets for the same account.
    const [[user]] = await connection.execute(
      `SELECT id,name,email,role,password_hash,login_failures,
              reset_required,session_version
         FROM users WHERE id=? FOR UPDATE`, [found.id],
    );
    if (!user) {
      await connection.commit();
      return fail(res, 401, 'Invalid email or password.');
    }
    if (user.reset_required) {
      await connection.commit();
      return fail(res, 423, 'Password reset required. Use Forgot password to receive a verification code.');
    }
    if (await bcrypt.compare(password, user.password_hash)) {
      await connection.execute(
        'UPDATE users SET login_failures=0,locked_until=NULL WHERE id=?',
        [user.id],
      );
      await connection.commit();
      return res.json({ user: userJson(user), token: sessionToken(user) });
    }
    const failures = Number(user.login_failures || 0) + 1;
    await connection.execute(
      `UPDATE users SET login_failures=?,reset_required=?,locked_until=NULL
         WHERE id=?`,
      [Math.min(3, failures), failures >= 3 ? 1 : 0, user.id],
    );
    await connection.commit();
    if (failures >= 3) {
      return fail(res, 423, 'Three incorrect passwords. Reset your password to access this account.');
    }
    return fail(res, 401, 'Invalid email or password.');
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}));

// User sees the same response whether or not an email address exists.
app.post('/api/auth/request-password-reset', recoveryRateLimit, wrap(async (req, res) => {
  const generic = { message: 'If that email is registered, a reset code will be sent shortly.' };
  const email = cleanEmail(req.body?.email);
  if (!validEmail(email)) return res.json(generic);
  if (!emailConfigured) {
    return fail(res, 503, 'Password recovery email is not configured on the server.');
  }
  const [user] = await query('SELECT id,email FROM users WHERE email=?', [email]);
  if (!user) return res.json(generic);
  const [recent] = await query(
    `SELECT (sent_at > DATE_SUB(NOW(), INTERVAL ${resetCodeCooldownSeconds} SECOND)) AS recently_sent
       FROM password_reset_codes WHERE user_id=?`, [user.id],
  );
  if (recent?.recently_sent) return res.json(generic);
  const code = randomInt(0, 1000000).toString().padStart(6, '0');
  const codeHash = resetCodeHash(user.id, code);
  await query(
    `INSERT INTO password_reset_codes(user_id,code_hash,expires_at,attempts,sent_at)
     VALUES(?,?,DATE_ADD(NOW(), INTERVAL ${resetCodeMinutes} MINUTE),0,NOW())
     ON DUPLICATE KEY UPDATE code_hash=VALUES(code_hash),
       expires_at=VALUES(expires_at),attempts=0,sent_at=NOW()`,
    [user.id, codeHash],
  );
  try {
    await mailer.sendMail({
      from: mailSettings.from,
      to: user.email,
      subject: 'Smart Travel Malaysia — Password reset code',
      text: `Your Smart Travel Malaysia password reset code is: ${code}\n\n` +
        `This code expires in ${resetCodeMinutes} minutes and can be used once.\n` +
        'If you did not ask for a password reset, ignore this message.',
    });
  } catch (error) {
    console.error('Password reset email delivery failed:', error.message);
    await query('DELETE FROM password_reset_codes WHERE user_id=? AND code_hash=?',
      [user.id, codeHash]);
    // Do not reveal whether the supplied email exists.
  }
  return res.json(generic);
}));

app.post('/api/auth/reset-password', recoveryRateLimit, wrap(async (req, res) => {
  const email = cleanEmail(req.body?.email);
  const code = req.body?.code;
  const newPassword = req.body?.newPassword;
  if (!validEmail(email) || typeof code !== 'string' ||
      !/^\d{6}$/.test(code) || !validPassword(newPassword)) {
    return fail(res, 400, 'Enter your email, 6-digit code, and a strong new password.');
  }
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const [[user]] = await connection.execute(
      'SELECT id,password_hash FROM users WHERE email=? FOR UPDATE', [email],
    );
    const [[reset]] = user ? await connection.execute(
      `SELECT code_hash,expires_at,attempts,(expires_at > NOW()) AS code_valid
         FROM password_reset_codes WHERE user_id=? FOR UPDATE`, [user.id],
    ) : [[]];
    const errorMessage = 'Invalid or expired reset code. Request a new code if needed.';
    if (!user || !reset || !reset.code_hash || !reset.code_valid || Number(reset.attempts) >= 5) {
      await connection.commit();
      return fail(res, 400, errorMessage);
    }
    const expected = Buffer.from(reset.code_hash, 'hex');
    const actual = Buffer.from(resetCodeHash(user.id, code), 'hex');
    if (!timingSafeEqual(expected, actual)) {
      await connection.execute(
        'UPDATE password_reset_codes SET attempts=attempts+1 WHERE user_id=?',
        [user.id],
      );
      await connection.commit();
      return fail(res, 400, errorMessage);
    }
    if (await bcrypt.compare(newPassword, user.password_hash)) {
      await connection.commit();
      return fail(res, 400, 'Choose a new password different from your previous password.');
    }
    const hashed = await bcrypt.hash(newPassword, 12);
    await connection.execute(
      `UPDATE users SET password_hash=?, login_failures=0, reset_required=0,
         locked_until=NULL,session_version=session_version+1 WHERE id=?`,
      [hashed, user.id],
    );
    await connection.execute('DELETE FROM password_reset_codes WHERE user_id=?', [user.id]);
    await connection.commit();
    return res.json({ ok: true, message: 'Password changed. Please log in with your new password.' });
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}));

app.get('/api/me', requireAuth, wrap(async (req, res) => {
  const [user] = await query(
    'SELECT id,name,email,role FROM users WHERE id=?',
    [req.userId],
  );
  if (!user) return fail(res, 401, 'Account no longer exists.');
  const [preferences] = await query(
    'SELECT interests,budget,duration_days,travel_style FROM preferences WHERE user_id=?',
    [req.userId],
  );
  return res.json({ user: userJson(user), preferences: preferences || null });
}));

app.get('/api/admin/summary', requireAuth, requireAdmin, wrap(async (_req, res) => {
  const [stats] = await query(
    `SELECT COUNT(*) AS totalUsers,
            COALESCE(SUM(role='admin'),0) AS admins
       FROM users`,
  );
  res.json({ totalUsers: Number(stats.totalUsers), admins: Number(stats.admins) });
}));

app.get('/api/preferences', requireAuth, wrap(async (req, res) => {
  const [preferences] = await query(
    'SELECT interests,budget,duration_days,travel_style FROM preferences WHERE user_id=?',
    [req.userId],
  );
  res.json(preferences || {});
}));

app.put('/api/preferences', requireAuth, wrap(async (req, res) => {
  const p = parsePreferences(req.body);
  if (!p) {
    return fail(res, 400, 'Select valid interests, budget and trip duration.');
  }
  await query(
    `INSERT INTO preferences(user_id,budget,duration_days,interests,travel_style)
     VALUES(?,?,?,?,?) ON DUPLICATE KEY UPDATE
     budget=VALUES(budget), duration_days=VALUES(duration_days),
     interests=VALUES(interests), travel_style=VALUES(travel_style)`,
    [req.userId, p.budget, p.duration_days, p.interests, p.travel_style],
  );
  res.json(p);
}));

// LESSON 03: All Malaysia read-only destinations (authenticated).
app.use('/api/destinations', requireAuth, createDestinationRouter(pool));

// CERITA Lesson 04.1: hotels inside CERITA, from mapped real-world records.
app.use('/api/hotels', requireAuth, createHotelRouter(pool));

// CERITA Module 01: protected, local-MySQL-only hotel browsing and TEST bookings.
app.use('/api/cerita-hotels', requireAuth, createHotelBrowserRouter(pool));

// Lesson 05 - protected, MySQL-backed smart planner.
app.use('/api/smart-trips', requireAuth, createSmartTripRouter(pool));

app.use((_req, res) => fail(res, 404, 'API route not found.'));
app.use((error, _req, res, _next) => {
  console.error('API error:', error.message);
  if (['ECONNREFUSED', 'ER_ACCESS_DENIED_ERROR', 'ER_BAD_DB_ERROR',
    'ER_NO_SUCH_TABLE', 'ER_BAD_FIELD_ERROR'].includes(error.code)) {
    return fail(res, 503,
      'Database unavailable. Start MySQL, import schema.sql and check backend/.env.');
  }
  return fail(res, 500, 'An unexpected server error occurred.');
});

app.listen(port, '0.0.0.0', () => {
  if (!emailConfigured) console.warn('Password reset email NOT configured: set SMTP_* in backend/.env.');
  console.log(`Smart Travel Malaysia V2 API running on http://localhost:${port}`);
});
