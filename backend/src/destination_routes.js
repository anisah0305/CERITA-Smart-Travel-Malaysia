// Lesson 03 add-on routes. This module never modifies account, reset or admin flows.
import { Router } from 'express';

const wrap = (fn) => (req, res, next) =>
  Promise.resolve(fn(req, res, next)).catch(next);

export function createDestinationRouter(pool) {
  const router = Router();
  const query = async (sql, args = []) => (await pool.execute(sql, args))[0];
  const toDestination = (row) => ({
    slug: row.slug,
    title: row.title,
    area_code: row.area_code,
    state: row.state,
    area_type: row.area_type,
    region: row.region,
    locality: row.locality,
    category: row.category,
    tags: row.interest_tags.split(',').filter(Boolean),
    description: row.description,
    visit_tip: row.visit_tip,
    district_id: row.district_id == null ? null : Number(row.district_id),
    district_name: row.district_name || null,
  });

  // All 13 states and 3 federal territories; ordered for Flutter state cards.
  router.get('/areas', wrap(async (_req, res) => {
    const rows = await query(
      'SELECT code, name, area_type, region FROM malaysia_areas ORDER BY display_order'
    );
    res.json({ areas: rows });
  }));

  // LESSON 03.1: district selection; 160 statistical units across 16 areas.
  router.get('/districts', wrap(async (req, res) => {
    const code = String(req.query.area || '').trim();
    const stateCodes = {
      johor:'01',kedah:'02',kelantan:'03',melaka:'04',
      'negeri-sembilan':'05',pahang:'06',penang:'07',perak:'08',
      perlis:'09',selangor:'10',terengganu:'11',sabah:'12',
      sarawak:'13','kuala-lumpur':'14',labuan:'15',putrajaya:'16'
    };
    if (code && !Object.hasOwn(stateCodes,code)) {
      return res.status(400).json({ error: 'Invalid state.' });
    }
    const reverse = Object.fromEntries(
      Object.entries(stateCodes).map(([area,id]) => [id,area])
    );
    const params = code ? [stateCodes[code]] : [];
    const districts = await query(`
      SELECT md.id, md.state_code, md.state_name, md.district_name,
             md.statistical_unit_only, COUNT(d.slug) AS place_count
      FROM malaysia_districts md
      LEFT JOIN malaysia_destination_districts mdd ON mdd.district_id=md.id
      LEFT JOIN malaysia_destinations d ON d.slug=mdd.destination_slug
        AND d.is_published=1
      ${code ? 'WHERE md.state_code=?' : ''}
      GROUP BY md.id,md.state_code,md.state_name,md.district_name,
               md.statistical_unit_only
      ORDER BY md.state_code,md.district_name
    `,params);
    res.json({ districts: districts.map(x => ({
      id:Number(x.id),area_code:reverse[x.state_code] || '',
      state_code:x.state_code,state_name:x.state_name,
      name:x.district_name,statistical_unit_only:Boolean(x.statistical_unit_only),
      place_count:Number(x.place_count)
    })) });
  }));

  // Query parameters are validated and always parameterized (never SQL-concatenated).
  router.get('/', wrap(async (req, res) => {
    const area = String(req.query.area || '').trim();
    const category = String(req.query.category || '').trim();
    const search = String(req.query.q || '').trim();
    const district = String(req.query.district || '').trim();
    if ((district && !/^[1-9][0-9]{0,8}$/.test(district)) ||
        area.length > 40 || category.length > 35 || search.length > 80 ||
        (area && !/^[a-z0-9-]+$/.test(area))) {
      return res.status(400).json({ error: 'Invalid destination search.' });
    }
    const args = [];
    let where = ' WHERE d.is_published=1';
    if (area) { where += ' AND d.area_code=?'; args.push(area); }
    if (district) { where += ' AND md.id=?'; args.push(Number(district)); }
    if (category) {
      if (!/^(nature|food|culture|beach|adventure|photography|city)$/i.test(category)) {
        return res.status(400).json({ error: 'Unknown travel category.' });
      }
      where += ' AND FIND_IN_SET(?,d.interest_tags)>0';
      args.push(category.toLowerCase());
    }
    if (search) {
      const pattern = `%${search.replace(/[\\%_]/g, '\\$&')}%`;
      where += " AND (d.title LIKE ? ESCAPE '\\\\' OR d.locality LIKE ? ESCAPE '\\\\' OR a.name LIKE ? ESCAPE '\\\\')";
      args.push(pattern, pattern, pattern);
    }
    const rows = await query(
      `SELECT d.slug,d.area_code,d.title,d.locality,d.category,d.interest_tags,
              d.description,d.visit_tip,a.name AS state,a.area_type,a.region,
              md.id AS district_id,md.district_name
       FROM malaysia_destinations d
       JOIN malaysia_areas a ON a.code=d.area_code
       LEFT JOIN malaysia_destination_districts mdd ON mdd.destination_slug=d.slug
       LEFT JOIN malaysia_districts md ON md.id=mdd.district_id` + where +
       ' ORDER BY a.display_order,d.title LIMIT 120', args
    );
    res.json({ destinations: rows.map(toDestination), count: rows.length });
  }));

  // Registered route last, so /areas is not mistaken for a destination slug.
  router.get('/:slug', wrap(async (req, res) => {
    const slug = req.params.slug;
    if (!/^[a-z0-9-]{1,110}$/.test(slug)) {
      return res.status(400).json({ error: 'Invalid destination ID.' });
    }
    const rows = await query(
      `SELECT d.slug,d.area_code,d.title,d.locality,d.category,d.interest_tags,
              d.description,d.visit_tip,a.name AS state,a.area_type,a.region,
              md.id AS district_id,md.district_name
       FROM malaysia_destinations d
       JOIN malaysia_areas a ON a.code=d.area_code
       LEFT JOIN malaysia_destination_districts mdd ON mdd.destination_slug=d.slug
       LEFT JOIN malaysia_districts md ON md.id=mdd.district_id
       WHERE d.slug=? AND d.is_published=1 LIMIT 1`, [slug]
    );
    if (!rows.length) return res.status(404).json({ error: 'Destination not found.' });
    res.json({ destination: toDestination(rows[0]) });
  }));

  return router;
}
