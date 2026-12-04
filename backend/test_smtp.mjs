
import 'dotenv/config';
import nodemailer from 'nodemailer';

const port = Number(process.env.SMTP_PORT || 587);

const transporter = nodemailer.createTransport({
  host: process.env.SMTP_HOST,
  port: port,
  secure: port === 465,
  requireTLS: port === 587,
  auth: {
    user: process.env.SMTP_USER,
    pass: process.env.SMTP_PASSWORD,
  },
});

async function testSMTP() {
  try {
    await transporter.verify();
    console.log('SUCCESS: Gmail SMTP connection verified!');
    console.log('Authentication and SMTP connection are working.');
    console.log('No email was sent.');
  } catch (error) {
    console.error('FAILED: Gmail SMTP verification.');
    console.error('Error code:', error.code || 'Unknown');
    console.error('SMTP response code:', error.responseCode || 'Not provided');
    process.exitCode = 1;
  } finally {
    transporter.close();
  }
}

testSMTP();
