// CERITA Lesson 04.2: source-backed STATIC hotel catalogue in MySQL.
// No Overpass, Booking.com, Google Maps or third-party search requests.
// Information is sourced from published directories; hotels' current operation,
// availability and prices are NOT confirmed. Real hotel bookings are not implemented.
import { Router } from 'express';

export function createHotelRouter(pool) {
  const router = Router();

  router.get('/nearby', async (req, res) => {
    const slug = String(req.query.slug || '').trim();
    if (!/^[a-z0-9-]{1,110}$/.test(slug)) {
      return res.status(400).json({ error: 'Choose a valid destination.' });
    }
    try {
      const [destinations] = await pool.execute(
        `SELECT d.title, d.locality, a.name AS state
         FROM malaysia_destinations AS d
         JOIN malaysia_areas AS a ON a.code=d.area_code
         WHERE d.slug=? AND d.is_published=1 LIMIT 1`, [slug]);
      if (!destinations.length) {
        return res.status(404).json({ error: 'Destination not found.' });
      }
      const [records] = await pool.execute(
        `SELECT h.id AS hotel_id, h.name, h.locality,
                h.accommodation_type, h.address, h.phone, h.website,
                h.source_url, DATE_FORMAT(h.last_source_review,'%Y-%m-%d') AS last_source_review,
                h.status_note, l.scope_label
         FROM malaysia_curated_hotel_destinations AS l
         JOIN malaysia_curated_hotels AS h ON h.id=l.hotel_id
         WHERE l.destination_slug=?
         ORDER BY CASE WHEN l.scope_label='local_area' THEN 0 ELSE 1 END,
                  h.name ASC LIMIT 20`, [slug]);
      const hotels = records.map(h => ({
        ...h,
        // Null (never 0): we have NOT geocoded or distance-verified these hotels.
        latitude: null, longitude: null, distance_km: null,
      }));
      res.json({
        hotels, destination: destinations[0].title,
        state: destinations[0].state,
        radius_km: null, cached: true,
        source: 'CERITA MySQL source-backed catalogue',
        notice: 'Published accommodation listings, not live availability. ' +
          'Regional options may be far from the attraction. ' +
          'Hotel operation, exact address and rates require confirmation.',
      });
    } catch (error) {
      console.error('CERITA static hotel lookup error:', error);
      res.status(500).json({
        error: 'Could not load the local hotel catalogue. Check that Lesson 04.2 SQL was imported.'
      });
    }
  });

  return router;
}
