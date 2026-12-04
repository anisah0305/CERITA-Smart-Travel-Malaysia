export function cleanName(raw) {
  return typeof raw === 'string' ? raw.trim() : '';
}

export function cleanEmail(raw) {
  return typeof raw === 'string' ? raw.trim().toLowerCase() : '';
}

export function validName(value) {
  return value.length >= 2 && value.length <= 120;
}

export function validEmail(value) {
  return value.length <= 190 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

export function validPassword(value) {
  return typeof value === 'string' &&
    value.length >= 8 && value.length <= 72 &&
    /[a-z]/i.test(value) && /\d/.test(value);
}

export function parsePreferences(body) {
  const allowed = new Set([
    'nature', 'food', 'culture', 'beach', 'adventure', 'photography',
  ]);
  const interests = typeof body?.interests === 'string'
    ? body.interests.split(',').map(x => x.trim().toLowerCase())
    : [];
  const chosen = [...new Set(interests)];
  const budget = Number(body?.budget);
  const durationDays = Number(body?.duration_days);
  const style = typeof body?.travel_style === 'string'
    ? body.travel_style.trim().toLowerCase() : '';
  if (chosen.length === 0 || chosen.some(x => !allowed.has(x)) ||
      !allowed.has(style) || !chosen.includes(style) ||
      !Number.isFinite(budget) || budget < 50 || budget > 50000 ||
      !Number.isInteger(durationDays) || durationDays < 1 || durationDays > 14) {
    return null;
  }
  return {
    interests: chosen.join(','),
    budget,
    duration_days: durationDays,
    travel_style: style,
  };
}
