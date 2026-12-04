import test from 'node:test';
import assert from 'node:assert/strict';
import {
  cleanEmail, validEmail, validName, validPassword, parsePreferences,
} from '../src/validators.js';

test('valid signup fields', () => {
  assert.equal(validName('Aina Sofea'), true);
  assert.equal(validName('A'), false);
  assert.equal(cleanEmail(' TEST@EXAMPLE.COM '), 'test@example.com');
  assert.equal(validEmail('test@example.com'), true);
  assert.equal(validEmail('wrong'), false);
  assert.equal(validPassword('Travel2026!'), true);
  assert.equal(validPassword('justletters'), false);
});

test('save only supported interests', () => {
  const valid = parsePreferences({
    interests: 'food,nature,food', travel_style: 'food',
    budget: 600, duration_days: 3,
  });
  assert.deepEqual(valid, {
    interests: 'food,nature', travel_style: 'food',
    budget: 600, duration_days: 3,
  });
  assert.equal(parsePreferences({
    interests: 'invalid', travel_style: 'invalid', budget: 600,
    duration_days: 3,
  }), null);
  assert.equal(parsePreferences({
    interests: 'food', travel_style: 'food', budget: -1,
    duration_days: 3,
  }), null);
});
