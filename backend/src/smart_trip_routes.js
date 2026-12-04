// CERITA Lesson 05: protected MySQL-only personalized hotel-first planner.
// No external hotel services or generative AI dependencies are invoked.
import { Router } from 'express';
import { STYLES, money, sortHotels, buildItinerary } from './smart_trip_engine.js';

const validMoney = (x, min, max) => typeof x === 'number' && Number.isFinite(x) && x >= min && x <= max;
const validInteger = (x, min, max) => Number.isInteger(x) && x >= min && x <= max;
const validDate = s => {
  if (typeof s !== 'string' || !/^\d{4}-\d\d-\d\d$/.test(s)) return null;
  const time = Date.parse(`${s}T00:00:00Z`);
  return Number.isFinite(time) && new Date(time).toISOString().slice(0,10) === s ? time : null;
};
const malaysiaToday = () => {
  const p = new Intl.DateTimeFormat('en-US', {timeZone:'Asia/Kuching',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date());
  const o = Object.fromEntries(p.filter(v=>v.type!=='literal').map(v=>[v.type,v.value]));
  return `${o.year}-${o.month}-${o.day}`;
};
const invalid = (res, message) => res.status(400).json({error:message});

export function createSmartTripRouter(pool) {
  const router = Router();
  const db = async (query, params=[]) => (await pool.execute(query,params))[0];

  router.get('/states', async (_req,res) => {
    try {
      const states = await db('SELECT code,name FROM malaysia_areas ORDER BY display_order');
      res.json({states, styles:STYLES});
    } catch(e) { console.error('SmartTrip states:',e); res.status(500).json({error:'Could not load Malaysian states.'}); }
  });

  router.get('/hotels', async (req,res) => {
    const state = String(req.query.state || '');
    const maxHotelNightly = Number(req.query.hotel_budget_nightly);
    const journeyStyle=String(req.query.journey_style || 'nature');
    if (!/^[a-z-]{2,40}$/.test(state) || !STYLES.includes(journeyStyle) || !validMoney(maxHotelNightly,1,10000))
      return invalid(res,'Choose a valid state and maximum hotel budget per room per night (RM).');
    try {
      const states = await db('SELECT code,name FROM malaysia_areas WHERE code=?',[state]);
      if (!states.length) return invalid(res,'Unknown state.');
      // All hotels for selected state; no made-up prices or third-party API calls.
      const hotels = await db(`
        SELECT h.id AS hotel_id,h.name,h.locality,h.accommodation_type,h.address,
               h.phone,h.website,h.status_note,
               r.nightly_rm,DATE_FORMAT(r.checked_on,'%Y-%m-%d') AS rate_checked_on,
               r.rate_note, stats.avg_rating, COALESCE(stats.rating_count,0) AS rating_count,
               mine.rating AS my_rating, COALESCE(tags.journey_tags,'') AS journey_tags
        FROM malaysia_curated_hotels h
        LEFT JOIN cerita_hotel_rates r ON r.hotel_id=h.id
        LEFT JOIN (SELECT hotel_id,ROUND(AVG(rating),2) AS avg_rating,COUNT(*) AS rating_count
                   FROM cerita_hotel_ratings GROUP BY hotel_id) stats ON stats.hotel_id=h.id
        LEFT JOIN cerita_hotel_ratings mine ON mine.hotel_id=h.id AND mine.user_id=?
        LEFT JOIN (SELECT hotel_id,GROUP_CONCAT(journey_style ORDER BY journey_style SEPARATOR ',') AS journey_tags
                   FROM cerita_hotel_journey_tags GROUP BY hotel_id) tags ON tags.hotel_id=h.id
        WHERE h.area_code=? ORDER BY h.locality,h.name`,[req.userId,state]);
      const ranked = sortHotels(hotels,maxHotelNightly,journeyStyle);
      res.json({state:states[0],journey_style:journeyStyle,hotel_budget_nightly_rm:maxHotelNightly,hotels:ranked,
        counts:{total:ranked.length,within_budget:ranked.filter(h=>h.budget_status==='within_budget').length,
          unknown_price:ranked.filter(h=>h.budget_status==='unknown_price').length,
          above_budget:ranked.filter(h=>h.budget_status==='above_budget').length},
        note:'Ranked by indicative price, documented journey-type tags, and CERITA user ratings; hotels with unknown price remain separate. Unrated properties have no invented stars. No room availability is confirmed.'});
    } catch(e) { console.error('SmartTrip hotels:',e); res.status(500).json({error:'Could not load hotel catalogue. Import Lesson 04.2 and Lesson 05 SQL.'}); }
  });

  router.post('/generate',async(req,res)=>{
    const input = req.body ?? {};
    const {state,journey_style,check_in,check_out,total_budget_rm,hotel_budget_nightly_rm,
      guests,rooms,hotel_id,meal_per_person_day_rm,transport_per_group_day_rm} = input;
    const hotelId = Number(hotel_id);
    const begin = validDate(check_in),end = validDate(check_out);
    if (!/^[a-z-]{2,40}$/.test(String(state || '')) || !STYLES.includes(journey_style))
      return invalid(res,'Choose a valid Malaysian state and journey type.');
    if (begin === null || end === null || end<=begin || end-begin > 13*86400000 || check_in < malaysiaToday())
      return invalid(res,'Choose future check-in and check-out dates (1–13 nights).');
    if (!validMoney(total_budget_rm,100,10000) || !validMoney(hotel_budget_nightly_rm,1,10000))
      return invalid(res,'Enter a trip budget RM100–RM10,000 and a hotel cap per room per night.');
    if (!validInteger(guests,1,8) || !validInteger(rooms,1,4) || !validInteger(hotelId,1,1000000))
      return invalid(res,'Choose valid guests, rooms and a hotel.');
    if (!validMoney(meal_per_person_day_rm,0,5000) || !validMoney(transport_per_group_day_rm,0,5000))
      return invalid(res,'Enter valid non-negative daily meal and transport allowances.');
    if (input.nightly_estimate_rm != null && !validMoney(input.nightly_estimate_rm,1,10000))
      return invalid(res,'The manually entered nightly quote must be greater than zero.');
    const interests = Array.isArray(input.interests) ? input.interests.filter(v=>typeof v==='string'&&v.length<=30).slice(0,10) : [];
    try {
      const rows = await db(`SELECT h.id,h.name,h.locality,h.area_code,h.status_note,r.nightly_rm,r.checked_on
        FROM malaysia_curated_hotels h LEFT JOIN cerita_hotel_rates r ON r.hotel_id=h.id
        WHERE h.id=? AND h.area_code=? LIMIT 1`,[hotelId,state]);
      const hotel = rows[0];
      if (!hotel) return invalid(res,'Choose a hotel in the selected state.');
      // The traveller may supply a personally observed quote. This is always labelled an estimate.
      const override = input.nightly_estimate_rm == null ? null : money(input.nightly_estimate_rm);
      const nightly = override ?? (hotel.nightly_rm == null ? null : money(hotel.nightly_rm));
      if (nightly === null) return res.status(422).json({error:'This hotel has no price stored. Enter a nightly quote/estimate to plan its cost.'});
      if (nightly > hotel_budget_nightly_rm) return res.status(422).json({error:'Selected hotel price exceeds your per-room nightly hotel budget.'});
      const nights = (end-begin)/86400000, days = nights+1;
      const hotelTotal = money(nightly*nights*rooms);
      const mealTotal = money(meal_per_person_day_rm*days*guests);
      const transportTotal = money(transport_per_group_day_rm*days);
      const committed = money(hotelTotal+mealTotal+transportTotal);
      if (committed>total_budget_rm) return res.status(422).json({
        error:`Estimated hotel (RM ${hotelTotal.toFixed(2)}) + meals + transport (RM ${money(mealTotal+transportTotal).toFixed(2)}) exceeds trip budget. Choose a cheaper hotel or adjust estimates.`
      });
      const destinations = await db(`
        SELECT d.slug,d.title,d.locality,d.category,d.interest_tags,d.visit_tip,
          c.entry_rm,DATE_FORMAT(c.checked_on,'%Y-%m-%d') AS fee_checked_on,
          stats.avg_rating,COALESCE(stats.rating_count,0) AS rating_count,
          mine.rating AS my_rating
        FROM malaysia_destinations d
        LEFT JOIN cerita_destination_costs c ON c.destination_slug=d.slug
        LEFT JOIN (SELECT destination_slug,ROUND(AVG(rating),2) AS avg_rating,COUNT(*) AS rating_count
                   FROM cerita_attraction_ratings GROUP BY destination_slug) stats
                   ON stats.destination_slug=d.slug
        LEFT JOIN cerita_attraction_ratings mine ON mine.destination_slug=d.slug AND mine.user_id=?
        WHERE d.area_code=? AND d.is_published=1`,[req.userId,state]);
      
const travel = buildItinerary({
  destinations,
  style: journey_style,
  interests,
  startDate: check_in,
  dayCount: days,
  guests,
  availableForActivities: money(
    total_budget_rm - committed
  ),

  // Use the location of the selected hotel
  hotelLocality: hotel.locality,

  // Prioritize nearby attractions
  maxDistanceKm: 35,
});
      const plannedTotal = money(committed+travel.knownEntryTotal);
      const plan = {
        label:'CERITA preference-based itinerary (prototype)',
        disclaimer:'This is a budget planning estimate, not a booking or confirmed total. Room availability, rates, travel distance, meals and unknown admission fees must be checked.',
        preferences:{state,journey_style,interests,check_in,check_out,guests,rooms,
          total_budget_rm,hotel_budget_nightly_rm,meal_per_person_day_rm,transport_per_group_day_rm},
        hotel:{id:hotel.id,name:hotel.name,locality:hotel.locality,nightly_rm:nightly,
          price_basis:override===null?'catalogue_indicative':'traveler_estimate',nights,rooms,
          hotel_total_rm:hotelTotal,booking_status:'not_booked',availability:'not_checked'},
        budget:{total_rm:money(total_budget_rm),hotel_rm:hotelTotal,meals_allowance_rm:mealTotal,
          transport_allowance_rm:transportTotal,priced_admissions_rm:travel.knownEntryTotal,
          accounted_rm:plannedTotal,unallocated_rm:money(total_budget_rm-plannedTotal),
          unknown_activity_fees:travel.unknownFeeStops,currency:'MYR',
          note:'Meals and transport are user-entered allowances. Unknown admissions and other expenses are excluded, so unallocated money is not guaranteed savings.'},
        itinerary:travel.days, omitted_for_known_cost:travel.omitted,
        scoring:'Hotel: known price relative to cap, manually reviewed journey tags (if any), and CERITA user ratings. Attractions: journey/interest match plus CERITA user ratings, fee-aware only when a checked fee exists. Unrated and unpriced remain unknown.'
      };
      const saved = await db(`INSERT INTO cerita_smart_trip_plans
        (user_id,area_code,hotel_id,check_in,check_out,total_budget_rm,
         hotel_budget_nightly_rm,proposed_nightly_rm,rate_origin,plan_json)
        VALUES (?,?,?,?,?,?,?,?,?,?)`,
        [req.userId,state,hotel.id,check_in,check_out,money(total_budget_rm),
         money(hotel_budget_nightly_rm),nightly,override===null?'catalogue_indicative':'traveler_estimate',JSON.stringify(plan)]);
      return res.status(201).json({plan_id:saved.insertId,plan});
    } catch(e) { console.error('SmartTrip generate:',e); res.status(500).json({error:'Could not generate the plan. Verify your Lesson 05 SQL tables.'}); }
  });

  // Logged-in users can submit or update one explicit rating per hotel/attraction.
  // These are CERITA community ratings, NOT verified hotel-guest reviews.
  router.post('/ratings',async(req,res)=>{
    const body=req.body || {};
    const rating=body.rating;
    if (!validInteger(rating,1,5)) return invalid(res,'Choose an integer rating from 1 to 5.');
    try {
      if (body.kind==='hotel') {
        const id=Number(body.hotel_id);
        if (!validInteger(id,1,1000000)) return invalid(res,'Choose a hotel.');
        const hotels=await db('SELECT id FROM malaysia_curated_hotels WHERE id=? LIMIT 1',[id]);
        if (!hotels.length) return invalid(res,'Hotel does not exist.');
        await db(`INSERT INTO cerita_hotel_ratings (user_id,hotel_id,rating)
          VALUES (?,?,?) ON DUPLICATE KEY UPDATE rating=VALUES(rating)`,[req.userId,id,rating]);
      } else if (body.kind==='attraction') {
        const slug=String(body.destination_slug || '');
        if (!/^[a-z0-9-]{2,110}$/.test(slug)) return invalid(res,'Choose a destination.');
        const places=await db('SELECT slug FROM malaysia_destinations WHERE slug=? LIMIT 1',[slug]);
        if (!places.length) return invalid(res,'Destination does not exist.');
        await db(`INSERT INTO cerita_attraction_ratings (user_id,destination_slug,rating)
          VALUES (?,?,?) ON DUPLICATE KEY UPDATE rating=VALUES(rating)`,[req.userId,slug,rating]);
      } else return invalid(res,'Select hotel or attraction.');
      res.json({saved:true,rating,note:'Your CERITA community rating has been saved; it is not a verified stay or visit.'});
    } catch(e) {console.error('SmartTrip rating:',e);res.status(500).json({error:'Could not save your rating. Import Lesson 05.1 SQL.'});}
  });

  router.get('/latest',async(req,res)=>{
    try {
      const rows=await db('SELECT id,plan_json,created_at FROM cerita_smart_trip_plans WHERE user_id=? ORDER BY id DESC LIMIT 1',[req.userId]);
      if(!rows.length) return res.json({plan:null});
      const raw=rows[0].plan_json;
      res.json({plan_id:rows[0].id,plan:typeof raw==='string'?JSON.parse(raw):raw});
    } catch(e) { console.error('SmartTrip latest:',e); res.status(500).json({error:'Could not load saved itinerary.'}); }
  });
  return router;
}
