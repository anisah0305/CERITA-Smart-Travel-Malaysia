// CERITA Module 1, tailored for uploaded lesson 04 + partial lesson 05 project.
// All browsing reads local MySQL only. Reservations are TEST records, not real inventory.
import { Router } from 'express';

const STYLES = ['nature','adventure','culture','food','beach','city','family','relaxation'];
const FACILITIES = ['pool','wifi','fitness','dining','meeting','shuttle','spa','family','tennis','beach','concierge',
  'parking','aircon','frontdesk','housekeeping','bathroom'];
// Area codes from existing CERITA malaysia_areas, not user-supplied district codes.
const DISTRICT_STATE_CODES = Object.freeze({
  johor:'01',kedah:'02',kelantan:'03',melaka:'04','negeri-sembilan':'05',
  pahang:'06',penang:'07',perak:'08',perlis:'09',selangor:'10',
  terengganu:'11',sabah:'12',sarawak:'13','kuala-lumpur':'14',
  labuan:'15',putrajaya:'16'
});
const clean = x => String(x ?? '').trim();
const money = x => Math.round(Number(x) * 100) / 100;
const positiveInt = (v,min,max) => Number.isInteger(Number(v)) && Number(v)>=min && Number(v)<=max;
const validMoney = (v,min,max) => typeof v==='number' && Number.isFinite(v) && v>=min && v<=max;
const validDate = s => {
  if(typeof s!=='string' || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return null;
  const n = Date.parse(`${s}T00:00:00Z`);
  return Number.isFinite(n) && new Date(n).toISOString().slice(0,10)===s ? n : null;
};
const todayMalaysia = () => {
  const data = new Intl.DateTimeFormat('en-CA', {timeZone:'Asia/Kuala_Lumpur',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(new Date());
  const byType=Object.fromEntries(data.filter(x=>x.type!=='literal').map(x=>[x.type,x.value]));
  return `${byType.year}-${byType.month}-${byType.day}`;
};
const errorResponse = (res,status,message) => res.status(status).json({error:message});

// These are search synonyms, NOT evidence that a hotel provides the facility.
// Verified facilities are read separately from cerita_hotel_facilities.
const FACILITY_WORDS = Object.freeze({
  pool: /\bswimming pool\b|children.?s pool|^(?:outdoor |indoor |rooftop )?pool$/i,
  wifi: /wi[ -]?fi|wireless internet|internet access/i,
  fitness: /gym|fitness|exercise room/i,
  dining: /restaurant|dining|caf[e\u00e9]|cafeteria|coffee house|coffee shop/i,
  meeting: /meeting|conference|banquet|business centre|business center|ballroom|seminar|multipurpose room|multifunction room|event hall|event space|function space/i,
  shuttle: /shuttle|airport transfer|transfer service|airport pick[ -]?up|airport drop[ -]?off|airport transportation|ferry terminal transfer/i,
  spa: /\bspa\b|massage|wellness centre|wellness center/i,
  family: /family room|family[ -]friendly|kids.? club|kids fun room|children.?s pool|playground|childcare/i,
  tennis: /tennis/i,
  beach: /beach access|beachfront|private beach/i,
  concierge: /concierge/i,
  parking: /\bparking\b|car park/i,
  aircon: /^(?!.*\b(?:function|meeting|conference)\b).*air[ -]?condition(?:ing|ed)/i,
  frontdesk: /front desk|reception/i,
  housekeeping: /housekeeping|room cleaning/i,
  bathroom: /private bathroom|en[ -]?suite bathroom/i
});

// Location hints help sort offers by journey type, but do not promise on-site amenities.
const LOCAL_STYLE_HINTS = Object.freeze({
  'Johor Bahru':['city','food','family'],
  'Batu Pahat':['city','food','culture'],
  'Kluang':['nature','food','adventure'],
  'Kota Tinggi':['beach','nature','family','adventure'],
  'Kulai':['city','food','family'],
  'Mersing':['beach','nature','adventure'],
  'Muar':['food','culture','city'],
  'Pontian':['nature','food','relaxation'],
  'Segamat':['nature','culture','relaxation'],
  'Tangkak':['nature','adventure','culture']
});

// Facility dropdown choices come from the hotels in the selected state/district.
// A count means the facility is RECORDED; Excel catalogue claims may not be verified.
export function availableFacilityChoices(records) {
  const counts = new Map(FACILITIES.map(key=>[key, {
    key, hotel_count:0, documented_count:0, catalogue_only_count:0
  }]));
  const used = new Set();
  for (const hotel of records) {
    const id = Number(hotel.hotel_id);
    if(!Number.isSafeInteger(id) || used.has(id)) continue;
    used.add(id);
    const documented = new Set(clean(hotel.facilities).split(',')
      .map(f=>f.trim().toLowerCase()).filter(Boolean));
    const imported = clean(hotel.imported_facilities).split('||')
      .map(f=>f.trim()).filter(Boolean);
    for (const key of FACILITIES) {
      const documentedMatch = documented.has(key);
      const catalogueMatch = !documentedMatch &&
        imported.some(name=>FACILITY_WORDS[key]?.test(name));
      if(!documentedMatch && !catalogueMatch) continue;
      const count = counts.get(key);
      count.hotel_count++;
      if(documentedMatch) count.documented_count++;
      else count.catalogue_only_count++;
    }
  }
  return FACILITIES.map(key=>counts.get(key))
    .filter(item=>item.hotel_count>0);
}

export function rankDocumentedHotels(records,{cap,style,facility,ratingMin=0,starMin=0,search=''}) {
  const word=clean(search).toLowerCase();
  const results=[];
  for(const r of records) {
    const verifiedFacilities=clean(r.facilities).split(',').map(x=>x.trim()).filter(Boolean);
    const importedFacilities=clean(r.imported_facilities).split('||').map(x=>x.trim()).filter(Boolean);
    const allFacilityNames=verifiedFacilities.length
      ? [...verifiedFacilities,...importedFacilities] : importedFacilities;
    const tags=clean(r.journey_tags).split(',').map(x=>x.trim()).filter(Boolean);
    const searchText=`${r.name} ${r.locality} ${r.district??''} ${r.address??''} ${r.accommodation_type??''}`.toLowerCase();
    if(word && !searchText.includes(word))continue;

    // Strictly distinguish documented amenities from unverified Excel amenities.
    const verifiedFacilityMatch=!facility || verifiedFacilities.includes(facility);
    const importedFacilityMatch=!!facility && !!FACILITY_WORDS[facility] &&
      importedFacilities.some(x=>FACILITY_WORDS[facility].test(x));
    const facilityMatchBasis=!facility?'not_requested':verifiedFacilityMatch
      ?'documented':importedFacilityMatch?'development_catalogue':'not_recorded';
    const facilityAcceptable=!facility||verifiedFacilityMatch||importedFacilityMatch;

    const facilityScore=!facility
      ?null
      :verifiedFacilityMatch
        ?100
        :importedFacilityMatch
          ?60
          :0;

    const checkedRate=r.nightly_rm==null?null:Number(r.nightly_rm);
    const developmentRate=r.development_min_room_rm==null?null:Number(r.development_min_room_rm);
    const catalogueBudget=r.catalogue_budget_rm==null?null:Number(r.catalogue_budget_rm);
    const verifiedPrice=Number.isFinite(checkedRate)&&checkedRate>0?checkedRate:null;
    const estimatedPrice=Number.isFinite(developmentRate)&&developmentRate>0?developmentRate:
      Number.isFinite(catalogueBudget)&&catalogueBudget>0?catalogueBudget:null;
    const searchPrice=verifiedPrice??estimatedPrice;
    const flexibleBudget=cap>=10000;
    const priceWithin=flexibleBudget || (searchPrice!==null&&searchPrice<=cap);
    const budgetBasis=verifiedPrice!=null?'checked_indicative_rate':
      estimatedPrice!=null?'illustrative_room_estimate':'unavailable';
    const budgetStatus=searchPrice==null?'unknown_price':
      searchPrice<=cap?'within_budget':'above_budget';

    // An illustrative 10-point score MUST NOT satisfy a verified rating filter.
    const count=Number(r.rating_count||0);
    const communityRating=count>0&&r.avg_rating!=null?Number(r.avg_rating):null;
    const externalRating=r.reference_rating==null?null:Number(r.reference_rating);
    // Genuine user/published scores are stored on a 0-5 scale.
    // The display and preference dropdown use 0-10: e.g. 4.2/5 -> 8.4/10.
    const verifiedRating5=communityRating??externalRating;
    const verifiedRating10=Number.isFinite(verifiedRating5) &&
      verifiedRating5>=0 && verifiedRating5<=5 ? verifiedRating5*2 : null;
    const ratingBasis=communityRating!=null?'CERITA community':
      externalRating!=null?'published snapshot':'not available';
    const rawIllustrative=r.imported_rating_origin==='illustrative' &&
      r.imported_guest_rating_10!=null ? Number(r.imported_guest_rating_10) : null;
    const illustrativeRating=rawIllustrative!=null &&
      Number.isFinite(rawIllustrative) && rawIllustrative>=0 && rawIllustrative<=10
      ?rawIllustrative:null;
    // A genuine rating below the requested threshold cannot be overridden by
    // an illustrative development score. Unrated hotels can still be shown as
    // clearly distinct planning matches when their illustrative score qualifies.
    const genuineRatingMatch=ratingMin===0 ||
      (verifiedRating10!=null && verifiedRating10>=ratingMin);
    const illustrativeRatingMatch=ratingMin>0 && verifiedRating10==null &&
      illustrativeRating!=null && illustrativeRating>=ratingMin;
    const ratingPass=genuineRatingMatch || illustrativeRatingMatch;

    // Property classification is independent of guest review scores.
    // A missing/conflicting or provisional star value cannot pass a star filter.
    const rawStar=r.hotel_star_rating==null?null:Number(r.hotel_star_rating);
    const hotelStars=Number.isFinite(rawStar)&&rawStar>=1&&rawStar<=5?rawStar:null;
    if(starMin>0&&(hotelStars===null||hotelStars!==starMin))continue;

    const district=clean(r.district);

    const journeyScores=Object.fromEntries(
      clean(r.journey_scores)
        .split(',')
        .filter(Boolean)
        .map(item=>{
          const [key,value]=item.split(':');
          return [key,Number(value)];
        })
    );

    const rawJourneyScore=journeyScores[style];

    const journeyScore=[50,80,100].includes(rawJourneyScore)
      ?rawJourneyScore:0;

    const journeyBasis=journeyScore===100
      ?'recorded facility'
      :journeyScore===80
        ?'supported local-area destination'
        :journeyScore===50
          ?'same-district destination'
          :'not recorded';
    const rateFit =
      flexibleBudget ||
      searchPrice == null ||
      !Number.isFinite(searchPrice) ||
      searchPrice <= 0 ||
      !Number.isFinite(cap) ||
      cap <= 0 ||
      searchPrice > cap
        ? 0
        : 0.70 + (
            0.30 * Math.max(
              0,
              Math.min(1, 1 - searchPrice / cap)
            )
          );
    const budgetWeight=flexibleBudget?0:50;
    const journeyWeight=30;
    const facilityWeight=facilityScore===null?0:20;

    const totalWeight=
      budgetWeight+journeyWeight+facilityWeight;

    const budgetScore=rateFit*100;

    const score=(
      budgetScore*budgetWeight+
      journeyScore*journeyWeight+
      (facilityScore??0)*facilityWeight
    )/totalWeight;

    const effectiveWeights={
      budget:Math.round(
        budgetWeight/totalWeight*10000
      )/100,
      journey:Math.round(
        journeyWeight/totalWeight*10000
      )/100,
      facility:Math.round(
        facilityWeight/totalWeight*10000
      )/100
    };

    // Exact match: checked price + documented amenities + valid published/user rating.
    // Planning match: estimated price / unverified amenities may help shortlist,
    // provided no requested preference is known to fail. Otherwise an alternative.
    const matchStatus=!priceWithin||!facilityAcceptable||!ratingPass
      ?'alternative'
      :verifiedPrice!=null&&verifiedFacilityMatch&&!illustrativeRatingMatch
        ?'checked_match':'planning_match';
    const differences=[];
    if(!flexibleBudget){
      if(searchPrice==null)differences.push('Nightly price is unavailable');
      else if(searchPrice>cap)differences.push('Price is above the selected budget');
      else if(verifiedPrice==null)differences.push('Price uses an illustrative room estimate');
    } else if(verifiedPrice==null && estimatedPrice!=null){
      differences.push('Price is an illustrative room estimate');
    }
    if(facility&&!facilityAcceptable)differences.push('Selected facility is not recorded');
    else if(facility&&importedFacilityMatch&&!verifiedFacilityMatch)
      differences.push('Facility comes from unverified catalogue data');
    if(ratingMin>0&&!ratingPass)
      differences.push(verifiedRating10==null?'No guest rating or qualifying illustrative score recorded':
        'Published/user rating is below the minimum');
    else if(illustrativeRatingMatch)
      differences.push('Rating match uses an illustrative catalogue score, not guest reviews');
    if(journeyScore===0)
      differences.push('No matching journey evidence is recorded');
    else if(journeyScore===50)
      differences.push('Journey relevance uses same-district destination evidence');
    else if(journeyScore===80)
      differences.push('Journey relevance uses a supported local-area destination link');
    else if(journeyScore===100)
      differences.push('Journey relevance uses recorded hotel facilities');

    const photo=(r.photo_url&&r.photo_license&&r.photo_credit)?r.photo_url:null;
    const roomCount=Number(r.room_type_count||0);
    results.push({...r,
      hotel_id:Number(r.hotel_id),nightly_rm:verifiedPrice,
      hotel_star_rating:hotelStars,
      provisional_hotel_star_rating:hotelStars===null && Number(r.hotel_id)===455 &&
        r.area_code==='kelantan' && r.hotel_star_verification_status==='provisional' &&
        Number(r.provisional_hotel_star_rating)===1 ? 1 : null,
      hotel_star_filter_basis:starMin===0?'not_requested':'published_classification',
      community_rating:communityRating,reference_rating:externalRating,
      rating_count:count,rating_basis:ratingBasis,
      verified_guest_rating_10:verifiedRating10,
      guest_rating_filter_basis:ratingMin===0?'not_requested':
        verifiedRating10!=null?'sourced_review':
        illustrativeRatingMatch?'illustrative_planning':'no_sourced_rating',
      illustrative_guest_rating_10:illustrativeRating,
      illustrative_rating_scale:illustrativeRating==null?null:10,
      facilities:verifiedFacilities, imported_facilities:importedFacilities,
      display_facilities:allFacilityNames,
      facilities_basis:verifiedFacilities.length?'documented catalogue':
        importedFacilities.length?'unverified development catalogue':'not available',
      selected_facility_basis:facilityMatchBasis,
      facility_preference_score:facilityScore,
      journey_tags:tags,journey_match:journeyScore>0,journey_relevance_score:journeyScore,
      journey_match_basis:journeyBasis,
      photo_url:photo,room_type_count:roomCount,
      development_min_room_rm:estimatedPrice,
      estimated_nightly_rm:searchPrice,
      budget_status:budgetStatus,budget_basis:budgetBasis,
      price_basis:verifiedPrice!=null?'checked indicative nightly rate':
        estimatedPrice!=null?'illustrative room estimate':'not verified',
      match_status:matchStatus,match_notes:differences,
      filter_evaluation:'Budget and facility preferences determine matches. Journey relevance affects ranking. Hotel stars use a 1–5 property classification; legacy guest-review filters use a separate 10-point scale.',
      description_basis:clean(r.imported_description)&&r.description===r.imported_description?'development catalogue':
        r.original_description?'existing catalogue':r.imported_description?'development catalogue':'not available',
      budget_suitability_score:flexibleBudget?null:Math.round(rateFit*1000)/10,
      recommendation_explanations:[
        ...(!flexibleBudget
          ? [
              searchPrice===null
                ? 'Nightly price is unavailable'
                : searchPrice<cap
                  ? `RM${(cap-searchPrice).toFixed(2)} below your nightly budget`
                  : searchPrice===cap
                    ? 'Within your selected nightly budget'
                    : `RM${(searchPrice-cap).toFixed(2)} above your nightly budget`
            ]
          : []),

        journeyScore===100
          ? `Recorded hotel facilities support your ${style} journey preference`
          : journeyScore===80
            ? `Supported local-area destination matches your ${style} preference`
            : journeyScore===50
              ? `A destination in the same district matches your ${style} preference`
              : `No matching ${style} journey evidence is recorded`,

        ...(facilityScore===null
          ? []
          : [
              facilityScore===100
                ? 'Your selected facility is documented'
                : facilityScore===60
                  ? 'Your selected facility is recorded in the catalogue'
                  : 'Your selected facility is not recorded'
            ])
      ],

      recommendation_method:'weighted_content_based',
      recommendation_weights:effectiveWeights,
      ranking_score:Math.round((score+1e-9)*10)/10
    });
  }
  const tiers={checked_match:0,planning_match:1,alternative:2};
  results.sort((a,b)=>(tiers[a.match_status]-tiers[b.match_status])||
    b.ranking_score-a.ranking_score||a.name.localeCompare(b.name));
  return results;
}

export function calculateTestBudget({totalBudget,nightly,rooms,nights,days,guests,mealsDaily,transportDaily}) {
  const hotel=money(nightly*rooms*nights);
  const meals=money(mealsDaily*guests*days);
  const transport=money(transportDaily*days);
  return {hotel_rm:hotel,meals_rm:meals,transport_rm:transport,
    remaining_rm:money(totalBudget-hotel-meals-transport)};
}

export function createHotelBrowserRouter(pool) {
  const router=Router();
  const db=async(sql,values=[]) => (await pool.execute(sql,values))[0];

  router.get('/browse',async(req,res)=>{
    const state=clean(req.query.state);
    const destinationSlug=clean(req.query.destination_slug);
    const districtText=clean(req.query.district_id);
    const districtId=districtText===''?null:Number(districtText);
    const style=clean(req.query.journey_style)||'nature';
    const facility=clean(req.query.facility);
    const search=clean(req.query.q);
    const cap=Number(req.query.hotel_budget_nightly??300);
    // Keep old 6–10 guest-review requests working; 1–5 means property stars.
    // New clients may explicitly send min_stars (and optionally min_guest_rating).
    const legacyRating=Number(req.query.min_rating??0);
    const starMin=Number(req.query.min_stars??(legacyRating>=1&&legacyRating<=5?legacyRating:0));
    const ratingMin=Number(req.query.min_guest_rating??(legacyRating>=6?legacyRating:0));
    if(!/^[a-z-]{2,40}$/.test(state)||!STYLES.includes(style)||
       !(facility===''||FACILITIES.includes(facility))||
       !(destinationSlug===''||/^[a-z0-9-]{2,110}$/.test(destinationSlug))||
       (districtId!==null&&!positiveInt(districtId,1,99999))||
       !Number.isFinite(cap)||cap<1||cap>10000||search.length>100||
       ![0,1,2,3,3.5,4,4.5,5,6,7,8,9,10].includes(legacyRating)||![0,1,2,3,3.5,4,4.5,5].includes(starMin)||
       ![0,6,7,8,9,10].includes(ratingMin)) {
      return errorResponse(res,400,'Check the state, budget or search filters.');
    }
    try {
      const states=await db('SELECT name FROM malaysia_areas WHERE code=?',[state]);
      if(states.length!==1)return errorResponse(res,400,'Choose a Malaysian state or Federal Territory.');
      // District_id is validated against the selected state before accessing hotels.
      // An explicit district takes precedence over destination-level regional options.
      let districtName=null;
      if(districtId!==null){
        const matches=await db('SELECT district_name FROM malaysia_districts WHERE id=? AND state_code=?',
          [districtId,DISTRICT_STATE_CODES[state]]);
        if(matches.length!==1)return errorResponse(res,400,'District does not belong to the selected state.');
        districtName=matches[0].district_name;
      }
      if(destinationSlug && districtId===null){
        const destinations=await db('SELECT slug FROM malaysia_destinations WHERE slug=? AND area_code=? AND is_published=1',[destinationSlug,state]);
        if(!destinations.length)return errorResponse(res,400,'Destination does not belong to the selected state.');
      }
      // Existing hotels may have manual district mappings in cerita_hotel_districts.
      // Imported catalogues use district IDs and may also have a display label.
      // Prefer the canonical district mapping; use imported labels only if no mapping exists.
      const params=[];
      const mapping=districtId===null&&destinationSlug
        ? `INNER JOIN malaysia_curated_hotel_destinations m ON m.hotel_id=h.id AND m.destination_slug=?`
        : '';
      if(destinationSlug && districtId===null)params.push(destinationSlug);

      // The imported district is a district, not necessarily the hotel's locality
      // (e.g., a Desaru hotel can belong to the Kota Tinggi district).
      const districtFilter=districtId===null?'':`
        AND EXISTS (
          SELECT 1
          FROM cerita_hotel_districts hd
          WHERE hd.hotel_id=h.id
          AND hd.district_id=?
        )`;
      const rows=await db(`SELECT h.id AS hotel_id,h.name,h.locality,h.area_code,h.address,h.accommodation_type,
            h.phone,h.website,h.status_note,h.source_url,
            r.nightly_rm,r.rate_note,DATE_FORMAT(r.checked_on,'%Y-%m-%d') AS rate_checked_on,
            COALESCE(NULLIF(CONVERT(imp.hotel_description USING utf8mb4) COLLATE utf8mb4_unicode_ci,''),
              NULLIF(CONVERT(p.description USING utf8mb4) COLLATE utf8mb4_unicode_ci,'')) AS description,
            p.description AS original_description,
            imp.hotel_description AS imported_description,
            p.description_source_url,p.photo_url,p.photo_credit,p.photo_license,p.photo_source_url,
            p.reference_min_rm,p.reference_max_rm,p.reference_price_source,
            p.reference_rating,p.reference_rating_provider,p.reference_rating_source,
            CASE WHEN imported_stars.hotel_id IS NOT NULL THEN
              CASE WHEN imported_stars.verification_status='published_listing'
                AND imported_stars.listed_stars_1_5 BETWEEN 1 AND 5
                THEN imported_stars.listed_stars_1_5 ELSE NULL END
              ELSE stars.star_rating END AS hotel_star_rating,
            CASE WHEN imported_stars.hotel_id IS NOT NULL THEN
              CONVERT(imported_stars.star_source_url USING utf8mb4) COLLATE utf8mb4_unicode_ci
              ELSE CONVERT(stars.source_url USING utf8mb4) COLLATE utf8mb4_unicode_ci END AS hotel_star_source_url,
            CASE WHEN imported_stars.hotel_id IS NOT NULL THEN
              CASE WHEN imported_stars.verification_status='published_listing'
                AND imported_stars.listed_stars_1_5 BETWEEN 1 AND 5
                THEN 'Published hotel classification' ELSE NULL END
              ELSE CONVERT(stars.source_label USING utf8mb4) COLLATE utf8mb4_unicode_ci END AS hotel_star_source_label,
            imported_stars.verification_status AS hotel_star_verification_status,
            CASE WHEN h.id=455 AND h.area_code='kelantan'
              AND imported_stars.verification_status='provisional'
              AND imported_stars.listed_stars_1_5=1
              THEN imported_stars.listed_stars_1_5 ELSE NULL END AS provisional_hotel_star_rating,
            budget_source.budget_reference_rm AS catalogue_budget_rm,
            imp.district AS district,imp.map_url AS map_url,
            imp.guest_rating_10 AS imported_guest_rating_10,
            imp.rating_origin AS imported_rating_origin,
            stat.avg_rating,COALESCE(stat.rating_count,0) AS rating_count,
            tags.journey_tags,tags.journey_scores,facility_list.facilities,
            imported_facility_list.imported_facilities,
            room_summary.room_type_count,room_summary.development_min_room_rm,
            ${districtId===null&&destinationSlug?'m.scope_label':'NULL AS scope_label'}
          FROM malaysia_curated_hotels h
          INNER JOIN cerita_hotel_public_30_ids public_list
            ON public_list.hotel_id=h.id AND public_list.area_code=h.area_code
          ${mapping}
          LEFT JOIN cerita_hotel_rates r ON r.hotel_id=h.id
          LEFT JOIN cerita_hotel_profiles p ON p.hotel_id=h.id
          LEFT JOIN cerita_hotel_star_classifications stars ON stars.hotel_id=h.id
          LEFT JOIN cerita_kedah_hotel_star_sources imported_stars ON imported_stars.hotel_id=h.id
          LEFT JOIN cerita_kedah_hotel_budget_sources budget_source ON budget_source.hotel_id=h.id
          LEFT JOIN cerita_imported_hotel_display imp ON imp.hotel_id=h.id
          LEFT JOIN (SELECT hotel_id,ROUND(AVG(rating),2) AS avg_rating,COUNT(*) AS rating_count
            FROM cerita_hotel_ratings GROUP BY hotel_id) stat ON stat.hotel_id=h.id
          LEFT JOIN (
 SELECT hotel_id,
        GROUP_CONCAT(journey_style) AS journey_tags,
        GROUP_CONCAT(
          CONCAT(journey_style, ':', journey_score)
        ) AS journey_scores
 FROM cerita_hotel_journey_scoring
 GROUP BY hotel_id
) tags ON tags.hotel_id=h.id
          LEFT JOIN (SELECT hotel_id,GROUP_CONCAT(facility_key) AS facilities
            FROM cerita_hotel_facilities GROUP BY hotel_id) facility_list ON facility_list.hotel_id=h.id
          LEFT JOIN (SELECT hotel_id,GROUP_CONCAT(facility_name SEPARATOR '||') AS imported_facilities
            FROM cerita_imported_hotel_facilities GROUP BY hotel_id) imported_facility_list
            ON imported_facility_list.hotel_id=h.id
          LEFT JOIN (SELECT hotel_id,COUNT(*) AS room_type_count,
              MIN(CASE WHEN is_demo=1 THEN nightly_rm END) AS development_min_room_rm
            FROM cerita_hotel_room_types GROUP BY hotel_id) room_summary
            ON room_summary.hotel_id=h.id
          WHERE h.area_code=? ${districtFilter} ORDER BY h.name`,
          [...params,state,...(districtId===null?[]:[districtId])]);
      const availableFacilities=availableFacilityChoices(rows);
      const hotels=rankDocumentedHotels(rows,{cap,style,facility,ratingMin,starMin,search});
      res.json({hotels,available_facilities:availableFacilities,
        state:states[0].name,total:hotels.length,
        selected_district_id:districtId,selected_district_name:districtName,
        selected_min_stars:starMin,selected_min_guest_rating:ratingMin,
        selected_destination:districtId===null?(destinationSlug||null):null,
        counts:{within_budget:hotels.filter(h=>h.budget_status==='within_budget').length,
          unknown_price:hotels.filter(h=>h.budget_status==='unknown_price').length,
          above_budget:hotels.filter(h=>h.budget_status==='above_budget').length,
          checked_matches:hotels.filter(h=>h.match_status==='checked_match').length,
          planning_matches:hotels.filter(h=>h.match_status==='planning_match').length,
          alternatives:hotels.filter(h=>h.match_status==='alternative').length},
        notice:'Facilities in the dropdown are listed against hotels in the selected area and may be unverified catalogue claims. '+
          'Hotels are from the existing CERITA MySQL catalogue, not an exhaustive live directory. '+
          (districtId!==null?'Hotels are selected using district mappings or imported district labels. ':'')+
          'Imported states use their selected hotel catalogues; other states use the existing address-recorded selection. '+
          'Main hotel results should show checked or indicative matches; nonmatches are supplied separately for optional alternatives. '+
          'Journey-style matches may use broad district hints; those are not hotel-specific amenity claims. '+
          'Imported Excel facilities, room prices and illustrative scores are development information, not verified hotel facts. '+
          'Hotel star classifications are separate from published guest reviews and CERITA community ratings. '+
          (districtId===null&&destinationSlug?'Destination-linked hotels may be regional gateway options. ':'')+
          'No live room availability or confirmed reservation is provided.'});
    }catch(e){console.error('CERITA browse:',e);return errorResponse(res,500,
      'Could not load hotel listings. Import the Module 1 SQL and check MySQL connection.');}
  });

  router.post('/test-bookings',async(req,res)=>{
    const b=req.body||{};
    const hotelId=Number(b.hotel_id);const state=clean(b.state);
    const checkIn=validDate(b.check_in),checkOut=validDate(b.check_out);
    const cap=Number(b.hotel_budget_nightly_rm),totalBudget=Number(b.total_budget_rm);
    const estimate=b.nightly_estimate_rm==null?null:Number(b.nightly_estimate_rm);
    const mealsDaily=Number(b.meal_per_person_day_rm),transportDaily=Number(b.transport_per_group_day_rm);
    const rooms=Number(b.rooms),guests=Number(b.guests);
    if(!positiveInt(hotelId,1,1000000)||!/^[a-z-]{2,40}$/.test(state)||
       !positiveInt(guests,1,8)||!positiveInt(rooms,1,4)||
       !validMoney(totalBudget,100,10000)||!validMoney(cap,1,10000)||
       !validMoney(mealsDaily,0,2000)||!validMoney(transportDaily,0,2000)||
       (estimate!=null&&!validMoney(estimate,1,10000))||
       checkIn===null||checkOut===null||checkOut<=checkIn||
       checkOut-checkIn>13*86400000||clean(b.check_in)<todayMalaysia())
      return errorResponse(res,400,'Enter valid dates (1–13 nights), guests, rooms and budgets.');
    const dest=clean(b.destination_slug);
    if(dest && !/^[a-z0-9-]{2,110}$/.test(dest))return errorResponse(res,400,'Invalid destination.');
    try {
      const hotels=await db(`SELECT h.id,h.name,h.area_code,r.nightly_rm
        FROM malaysia_curated_hotels h LEFT JOIN cerita_hotel_rates r ON r.hotel_id=h.id
        WHERE h.id=? AND h.area_code=?`,[hotelId,state]);
      if(!hotels.length)return errorResponse(res,400,'Choose a hotel listed in this state.');
      if(dest){
        const places=await db('SELECT slug FROM malaysia_destinations WHERE slug=? AND area_code=?',[dest,state]);
        if(!places.length)return errorResponse(res,400,'Destination does not match the hotel state.');
      }
      
      // Get the selected room ID, if provided.
      const roomTypeId =
        b.room_type_id == null
          ? null
          : Number(b.room_type_id);

      if (
        roomTypeId !== null &&
        !positiveInt(roomTypeId, 1, 2147483647)
      ) {
        return errorResponse(
          res, 400, 'Choose a valid room type.'
        );
      }

      let selectedRoom = null;

      // Verify the room belongs to the selected hotel.
      if (roomTypeId !== null) {
        const roomRecords = await db(
          `SELECT
             id,
             room_name,
             max_guests,
             nightly_rm,
             is_demo
           FROM cerita_hotel_room_types
           WHERE id = ? AND hotel_id = ?
           LIMIT 1`,
          [roomTypeId, hotelId]
        );

        if (!roomRecords.length) {
          return errorResponse(
            res, 400,
            'This room does not belong to the selected hotel.'
          );
        }

        selectedRoom = roomRecords[0];

        // Check room capacity when recorded.
        if (selectedRoom.max_guests != null) {
          const totalCapacity =
            Number(selectedRoom.max_guests) * rooms;

          if (guests > totalCapacity) {
            return errorResponse(
              res, 422,
              'The selected room cannot accommodate all guests.'
            );
          }
        }
      }

      // Read the room price directly from MySQL.
      const roomRate =
        selectedRoom?.nightly_rm == null
          ? null
          : Number(selectedRoom.nightly_rm);

      const hotelRate =
        hotels[0].nightly_rm == null
          ? null
          : Number(hotels[0].nightly_rm);

      // Selected room price takes priority.
      const nightly = roomRate ?? estimate ?? hotelRate;

      if (nightly == null) {
        return errorResponse(
          res, 422,
          'Enter an estimated nightly price to continue.'
        );
      }

      if (nightly > cap) {
        return errorResponse(
          res, 422,
          'The room price exceeds your hotel budget per night.'
        );
      }

      // Preserve the existing database price-basis options.
      // Illustrative room prices are not treated as verified quotes.
      const rateBasis =
        roomRate != null
          ? (
              Number(selectedRoom.is_demo) === 1
                ? 'traveler_estimate'
                : 'catalogue_indicative'
            )
          : (
              estimate == null
                ? 'catalogue_indicative'
                : 'traveler_estimate'
            );

      const nights =
        (checkOut - checkIn) / 86400000;

      const days = nights + 1;

      const budget = calculateTestBudget({
        totalBudget,
        nightly,
        rooms,
        nights,
        days,
        guests,
        mealsDaily,
        transportDaily
      });

      if (budget.remaining_rm < 0) {
        return errorResponse(
          res, 422,
          'The estimated trip cost exceeds your total budget.'
        );
      }

      // Save the selected room with the booking request.
      const result = await db(
        `INSERT INTO cerita_test_hotel_bookings
         (
           user_id,
           hotel_id,
           room_type_id,
           area_code,
           destination_slug,
           check_in,
           check_out,
           guests,
           rooms,
           total_budget_rm,
           hotel_budget_nightly_rm,
           nightly_estimate_rm,
           nightly_basis,
           hotel_total_rm,
           meals_allowance_rm,
           transport_allowance_rm,
           remaining_for_activities_rm,
           status
         )
         VALUES (
           ?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,
           'test_pending'
         )`,
        [
          req.userId,
          hotelId,
          roomTypeId,
          state,
          dest || null,
          b.check_in,
          b.check_out,
          guests,
          rooms,
          totalBudget,
          cap,
          nightly,
          rateBasis,
          budget.hotel_rm,
          budget.meals_rm,
          budget.transport_rm,
          budget.remaining_rm
        ]
      );

      res.status(201).json({
        booking_id: result.insertId,
        hotel_name: hotels[0].name,
        room_type_id: roomTypeId,
        room_name: selectedRoom?.room_name ?? null,
        booking_status: 'test_pending',
        price_basis: rateBasis,
        nights,
        days,
        nightly_rm: nightly,
        budget,
        notice:
          'Booking request recorded for trip planning. ' +
          'No room has been reserved or confirmed and no payment was taken.'
      });

    }catch(e){console.error('CERITA test booking:',e);return errorResponse(res,500,'Could not save the test reservation. Check Module 1 SQL.');}
  });

  router.get('/test-bookings',async(req,res)=>{
    try {
      const rows=await db(`SELECT b.id,b.hotel_id,h.name AS hotel_name,b.area_code,b.check_in,b.check_out,b.rooms,b.guests,
        b.nightly_estimate_rm,b.hotel_total_rm,b.remaining_for_activities_rm,b.nightly_basis,b.status,b.created_at
        FROM cerita_test_hotel_bookings b JOIN malaysia_curated_hotels h ON h.id=b.hotel_id
        WHERE b.user_id=? ORDER BY b.created_at DESC LIMIT 30`,[req.userId]);
      res.json({bookings:rows,notice:'These are simulated reservations; hotels have not confirmed them.'});
    }catch(e){console.error('CERITA my test bookings:',e);return errorResponse(res,500,'Could not load test reservations.');}
  });
  
  // CERITA - Hotel Room Types API
  // Retrieves documented or clearly marked demo room types.
  // This endpoint does NOT confirm actual room availability.

  router.get('/:hotelId/rooms', async (req, res) => {
    const hotelId = Number(req.params.hotelId);

    if (
      !/^\d+$/.test(req.params.hotelId) ||
      !Number.isSafeInteger(hotelId) ||
      hotelId < 1 ||
      hotelId > 2147483647
    ) {
      return res.status(400).json({
        error: 'Invalid hotel ID.',
      });
    }

    try {
      // Confirm that the hotel exists.
      const hotels = await db(
        `SELECT id, name
         FROM malaysia_curated_hotels
         WHERE id = ?
         LIMIT 1`,
        [hotelId]
      );

      if (hotels.length === 0) {
        return res.status(404).json({
          error: 'Hotel not found.',
        });
      }

      // Get room types belonging to this hotel.
      const rows = await db(
        `SELECT
           id,
           hotel_id,
           room_name,
           bed_configuration,
           max_guests,
           room_description,
           nightly_rm,
           details_source_url,
           rate_source_url,
           rate_checked_on,
           is_demo
         FROM cerita_hotel_room_types
         WHERE hotel_id = ?
         ORDER BY is_demo ASC, room_name ASC`,
        [hotelId]
      );

      const rooms = rows.map((room) => ({
        ...room,
        nightly_rm:
          room.nightly_rm == null
            ? null
            : Number(room.nightly_rm),
        is_demo: Boolean(room.is_demo),
      }));

      return res.json({
        hotel_id: hotelId,
        hotel_name: hotels[0].name,
        room_count: rooms.length,
        rooms,
        notice:
          'Room information is for planning and academic test bookings. Actual availability is not confirmed.',
      });
    } catch (error) {
      console.error('CERITA room types:', error);

      return res.status(500).json({
        error: 'Unable to load hotel room types.',
      });
    }
  });

  return router;
}
