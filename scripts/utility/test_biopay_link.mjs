import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {parseRequest,operatorsForCountry} from '../../web/momo-request/request.js';
const load=name=>JSON.parse(readFileSync(new URL('../../assets/utility/'+name+'.json',import.meta.url)));
const countries=load('payment_countries'), catalog=load('operator_menus');

test('accepts only the versioned country, receiving number and valid currency amount', () => {
  assert.equal(Object.keys(countries).length,54);
  assert.deepEqual(parseRequest('#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=1500.25',countries), {
    country:'KE', label:'Kenya', currency:'KES', number:'+254700000001', amount:'1500.25',
  });
  assert.equal(parseRequest('#v=2&cc=TZ&cur=TZS&to=0712345678&amount=1.5',countries).currency,'TZS');
  assert.equal(parseRequest('#v=2&cc=RW&cur=RWF&to=0780000001&amount=1500',countries).currency,'RWF');
  for (const value of [
    '', '?v=2&cc=KE&cur=KES&to=%2B254700000001&amount=1500',
    '#v=1&cc=KE&cur=KES&to=%2B254700000001&amount=1500',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=1500&payer=123',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=1500&amount=1',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=0',
    '#v=2&cc=RW&cur=RWF&to=%2B250780000001&amount=1.5',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001%3B123&amount=1500',
    '#v=2&cc=KE&cur=KES&to=%3Cem%3E&amount=1500',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=1500%0A',
    '#v=2&cc=KE&cur=RWF&to=0700000001&amount=1500',
    '#v=2&cc=XX&cur=KES&to=%2B254700000001&amount=1500',
    '#v=2&cc=KE&cur=KES&to=%2B254700000001&amount=' + '1'.repeat(120),
  ]) assert.equal(parseRequest(value,countries),null);
});

test('operator lookup is country-specific and only accepts literal catalog menus', () => {
  assert.equal(operatorsForCountry(catalog,'KE')[0].menu,'*334#');
  assert.equal(operatorsForCountry(catalog,'GH')[0].menu,'*170#');
  assert.equal(operatorsForCountry(catalog,'KM')[0].menu,'#444*1*2#');
  assert.deepEqual(operatorsForCountry(catalog,'ER'),[]);
  assert.deepEqual(operatorsForCountry({...catalog,operators:[{
    ...catalog.operators[0],iso:'KE',menu:'tel:untrusted'
  }]},'KE'),[]);
});
