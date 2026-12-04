
 // CERITA Smart Travel Recommendation Engine
 // Content-based recommendations using interests,
 // catalogue information, location and budget.
 // Does not verify live prices or hotel availability.

export const STYLES = [
  'nature', 'adventure', 'culture', 'food',
  'beach', 'city', 'family', 'relaxation',
];

const MATCHES = {
  nature: ['nature', 'photography'],
  adventure: ['adventure', 'nature'],
  culture: ['culture', 'photography'],
  food: ['food', 'culture'],
  beach: ['beach', 'nature'],
  city: ['culture', 'food', 'photography'],
  family: ['nature', 'culture', 'food'],
  relaxation: ['nature', 'beach', 'photography'],
};

export const money = value =>
  Math.round(
    (Number(value) + Number.EPSILON) * 100
  ) / 100;

// HOTEL RECOMMENDATION

const tagsFor = hotel =>
  String(hotel.journey_tags || '')
    .split(',')
    .map(tag => tag.trim().toLowerCase())
    .filter(Boolean);

const ratingSignal = (average, count, maxPoints) => {
  const n = Number(count) || 0;
  const avg = Number(average);

  return n > 0 && Number.isFinite(avg)
    ? maxPoints *
        (Math.max(1, Math.min(5, avg)) / 5) *
        n / (n + 2)
    : 0;
};

export function sortHotels(
  hotels,
  nightlyLimit,
  journeyStyle = 'nature'
) {
  const cap = Number(nightlyLimit);

  const budgetStatus = hotel =>
    hotel.nightly_rm == null
      ? 'unknown_price'
      : Number(hotel.nightly_rm) <= cap
        ? 'within_budget'
        : 'above_budget';

  const rank = {
    within_budget: 0,
    unknown_price: 1,
    above_budget: 2,
  };

  return hotels.map(hotel => {
    const rate = hotel.nightly_rm == null
      ? null
      : money(hotel.nightly_rm);

    const tagMatch =
      tagsFor(hotel).includes(journeyStyle);

    const pricePoints =
      rate !== null && cap > 0 && rate <= cap
        ? 45 * (
            1 - 0.5 * Math.min(rate / cap, 1)
          )
        : 0;

    const stylePoints = tagMatch ? 35 : 0;

    const reviewPoints = ratingSignal(
      hotel.avg_rating,
      hotel.rating_count,
      20
    );

    const bucket = budgetStatus(hotel);

    const notes = [
      bucket === 'within_budget'
        ? 'Indicative rate fits your hotel cap'
        : bucket === 'above_budget'
          ? 'Known indicative rate exceeds your hotel cap'
          : 'No checked price recorded',

      tagMatch
        ? `Reviewed tag matches your ${journeyStyle} journey`
        : 'Journey-type suitability not documented for this hotel',

      Number(hotel.rating_count) > 0
        ? `CERITA user average ${Number(hotel.avg_rating).toFixed(1)}/5 (${Number(hotel.rating_count)} ratings)`
        : 'No CERITA user ratings yet',
    ];

    return {
      ...hotel,
      nightly_rm: rate,
      budget_status: bucket,

      rate_source: rate === null
        ? 'not_available'
        : 'catalogue_indicative',

      avg_rating: Number(hotel.rating_count) > 0
        ? Number(hotel.avg_rating)
        : null,

      rating_count:
        Number(hotel.rating_count) || 0,

      journey_match: tagMatch,

      journey_match_known:
        tagsFor(hotel).length > 0,

      recommendation_score: money(
        pricePoints + stylePoints + reviewPoints
      ),

      recommendation_reason: notes.join(' · '),
    };
  }).sort((a, b) =>
    rank[a.budget_status] - rank[b.budget_status] ||
    b.recommendation_score - a.recommendation_score ||
    (a.nightly_rm ?? Infinity) -
      (b.nightly_rm ?? Infinity) ||
    String(a.name).localeCompare(String(b.name))
  );
}

// ATTRACTION PREFERENCE MATCHING

export function recommendationScore(
  place,
  journeyStyle,
  interests = []
) {
  const tags = new Set(
    String(place.interest_tags ?? '')
      .toLowerCase()
      .split(',')
      .map(tag => tag.trim())
      .filter(Boolean)
  );

  const desired = new Set(
    [
      ...(MATCHES[journeyStyle] || []),
      ...interests,
    ]
      .map(tag =>
        String(tag).trim().toLowerCase()
      )
      .filter(Boolean)
  );

  let score = 1;

  for (const keyword of desired) {
    if (tags.has(keyword)) {
      score += 4;
    }
  }

  if (
    String(place.category || '').toLowerCase() ===
    journeyStyle
  ) {
    score += 5;
  }

  score += ratingSignal(
    place.avg_rating,
    place.rating_count,
    7
  );

  return money(score);
}

// LOCATION FILTERING

const normalizeLocality = value =>
  String(value ?? '')
    .toLowerCase()
    .replace(/\b(city|district|daerah)\b/g, '')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();

const readCoordinate = (
  value,
  minimum,
  maximum
) => {
  if (
    value === null ||
    value === undefined ||
    value === ''
  ) {
    return null;
  }

  const n = Number(value);

  return Number.isFinite(n) &&
    n >= minimum &&
    n <= maximum
      ? n
      : null;
};

const getPosition = place => {
  const latitude = readCoordinate(
    place.latitude ?? place.lat,
    -90,
    90
  );

  const longitude = readCoordinate(
    place.longitude ??
      place.lng ??
      place.long,
    -180,
    180
  );

  if (
    latitude === null ||
    longitude === null
  ) {
    return null;
  }

  return { latitude, longitude };
};

// Haversine straight-line distance.
// This is not actual road distance or travel time.

const distanceKm = (from, to) => {
  const rad = angle => angle * Math.PI / 180;

  const dLat = rad(
    to.latitude - from.latitude
  );

  const dLon = rad(
    to.longitude - from.longitude
  );

  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(rad(from.latitude)) *
    Math.cos(rad(to.latitude)) *
    Math.sin(dLon / 2) ** 2;

  return 6371 * 2 * Math.atan2(
    Math.sqrt(a),
    Math.sqrt(1 - a)
  );
};

function isLocalAttraction(
  place,
  hotelLocality,
  hotelPosition,
  maxDistanceKm
) {
  const placePosition = getPosition(place);

  // Use coordinates only when both positions exist.
  if (hotelPosition && placePosition) {
    return distanceKm(
      hotelPosition,
      placePosition
    ) <= maxDistanceKm;
  }

  // Otherwise require the same locality.
  return Boolean(hotelLocality) &&
    normalizeLocality(place.locality) ===
      normalizeLocality(hotelLocality);
}

// SMART ITINERARY GENERATOR

export function buildItinerary({
  destinations,
  style,
  interests = [],
  startDate,
  dayCount,
  guests,
  availableForActivities,

  // New optional hotel location information.
  hotelLocality = null,
  hotelLatitude = null,
  hotelLongitude = null,
  maxDistanceKm = 35,
}) {
  const daysCount = Math.max(
    0,
    Math.floor(Number(dayCount) || 0)
  );

  const guestCount = Math.max(
    1,
    Math.floor(Number(guests) || 1)
  );

  const available =
    Number(availableForActivities);

  let left = money(
    Number.isFinite(available) &&
    available > 0
      ? available
      : 0
  );

  const hotelPosition = getPosition({
    latitude: hotelLatitude,
    longitude: hotelLongitude,
  });

  const locationProvided =
    Boolean(normalizeLocality(hotelLocality)) ||
    Boolean(hotelPosition);

  const radius =
    Number.isFinite(Number(maxDistanceKm)) &&
    Number(maxDistanceKm) > 0
      ? Number(maxDistanceKm)
      : 35;

  // Filter attractions near the selected hotel.
  // If hotel location is unavailable, retain
  // existing state-wide recommendations.

  const candidates = (
    Array.isArray(destinations)
      ? destinations
      : []
  )
    .filter(place =>
      !locationProvided ||
      isLocalAttraction(
        place,
        hotelLocality,
        hotelPosition,
        radius
      )
    )
    .sort((a, b) =>
      recommendationScore(
        b,
        style,
        interests
      ) -
      recommendationScore(
        a,
        style,
        interests
      ) ||
      String(a.title).localeCompare(
        String(b.title)
      )
    );

  // Prepare day-by-day itinerary.

  const days = Array.from(
    { length: daysCount },
    (_, index) => {
      const date = new Date(
        Date.parse(`${startDate}T00:00:00Z`) +
        index * 86400000
      ).toISOString().slice(0, 10);

      return {
        day: index + 1,
        date,
        stops: [],
        note: '',
      };
    }
  );

  let knownEntryTotal = 0;
  let unknownFeeStops = 0;

  const omitted = [];

  // Allow two attractions on ordinary days
  // and one attraction on the checkout day.

  const maxStops = days.map((_, index) =>
    daysCount > 1 &&
    index === daysCount - 1
      ? 1
      : 2
  );

  // Spread activities across available days.

  let nextDay = 0;

  for (const candidate of candidates) {
    const hasFee =
      candidate.entry_rm !== null &&
      candidate.entry_rm !== undefined &&
      candidate.entry_rm !== '' &&
      Number.isFinite(
        Number(candidate.entry_rm)
      ) &&
      Number(candidate.entry_rm) >= 0;

    const entryPerPerson = hasFee
      ? money(candidate.entry_rm)
      : null;

    const entryForGroup = hasFee
      ? money(
          entryPerPerson * guestCount
        )
      : null;

    // Skip known fees that exceed the budget.

    if (
      hasFee &&
      entryForGroup > left
    ) {
      omitted.push(candidate.title);
      continue;
    }

    // Locate the next day with an available slot.

    let slot = -1;

    for (
      let offset = 0;
      offset < daysCount;
      offset++
    ) {
      const i =
        (nextDay + offset) % daysCount;

      if (
        days[i].stops.length < maxStops[i]
      ) {
        slot = i;
        break;
      }
    }

    if (slot < 0) break;

    // Deduct only known admission costs.

    if (hasFee) {
      left = money(
        left - entryForGroup
      );

      knownEntryTotal = money(
        knownEntryTotal + entryForGroup
      );
    } else {
      unknownFeeStops++;
    }

    // Add attraction details.

    days[slot].stops.push({
      slug: candidate.slug,
      title: candidate.title,
      locality: candidate.locality,
      category: candidate.category,
      visit_tip: candidate.visit_tip,

      relevance_score:
        recommendationScore(
          candidate,
          style,
          interests
        ),

      fee_per_person_rm:
        entryPerPerson,

      estimated_group_fee_rm:
        entryForGroup,

      fee_status: hasFee
        ? 'indicative_checked'
        : 'unknown',

      avg_rating:
        Number(candidate.rating_count) > 0
          ? Number(candidate.avg_rating)
          : null,

      rating_count:
        Number(candidate.rating_count) || 0,

      reason:
        `Matches your ${style} journey and interests. ` +
        (
          Number(candidate.rating_count) > 0
            ? 'CERITA user ratings were considered.'
            : 'No CERITA user ratings yet; ranking uses interests.'
        ),
    });

    nextDay =
      (slot + 1) % daysCount;
  }

  // Add daily notes.

  for (const day of days) {
    day.note = day.stops.length
      ? 'Verify opening hours, transfers, admission fees and travel time before visiting.'
      : 'Free time: no additional suitable attraction was scheduled.';
  }

  const locationNote = locationProvided
    ? 'Attractions were filtered using available locality labels or straight-line coordinates; actual travel routes and times are unverified.'
    : 'Hotel locality was not provided, so attraction proximity could not be checked.';

  return {
    days,
    knownEntryTotal,
    left,
    unknownFeeStops,
    omitted,

    note:
      `Content-based itinerary. ${locationNote} ` +
      'Unknown fees are not deducted from the available budget, ' +
      'and room availability is not confirmed.',
  };
}
