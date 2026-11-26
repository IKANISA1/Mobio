import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
const { PGlite } = await import(process.env.PGLITE_ENTRY || '@electric-sql/pglite');
const db = new PGlite();
const a = '10000000-0000-4000-8000-000000000001';
const b = '10000000-0000-4000-8000-000000000002';
const settings = async (id, anon=true) => {
  await db.query("select set_config('request.jwt.claims', $1, false)", [JSON.stringify({sub:id, is_anonymous:anon})]);
};
try {
  await db.exec(`create role anon; create role authenticated;
    create schema auth; create table auth.users(id uuid primary key);
    create function auth.jwt() returns jsonb language sql stable as
      $$select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb$$;
    create function auth.uid() returns uuid language sql stable as $$select (auth.jwt()->>'sub')::uuid$$;
    grant usage on schema auth to authenticated;
    insert into auth.users values ('${a}'), ('${b}');`);
  await db.exec(await readFile(new URL('./schema.sql', import.meta.url),'utf8'));
  await db.exec('set role authenticated');
  await settings(a);
  const sql = (country, date) => `insert into public.mobio_utility_posts
    (country,kind,driver_mode,origin,destination,departure_at,whatsapp)
    values ('${country}','offer','oneOff','Town A','Town B',${date},'+254712345678') returning id`;
  const [{id}] = (await db.query(sql('KE', "now()+interval '1 day'"))).rows;
  assert.equal((await db.query("select id from public.mobio_utility_my_posts('KE')")).rows.length,1);
  await assert.rejects(db.query('select owner_id from public.mobio_utility_posts'),{code:'42501'});
  await assert.rejects(db.query(sql('XX', "now()+interval '1 day'")),{code:'23514'});
  await assert.rejects(db.query(sql('KE', "now()-interval '1 day'")),{code:'42501'});
  await settings(b);
  assert.equal((await db.query("select id from public.mobio_utility_posts where country='KE'")).rows[0].id,id);
  assert.equal((await db.query("select id from public.mobio_utility_my_posts('KE')")).rows.length,0);
  assert.equal((await db.query('select public.mobio_utility_withdraw($1) as ok',[id])).rows[0].ok,false);
  await assert.rejects(db.query("update public.mobio_utility_posts set status='withdrawn'"),{code:'42501'});
  await settings(a,false);
  assert.equal((await db.query("select id from public.mobio_utility_posts")).rows.length,0);
  await assert.rejects(db.query(sql('KE', "now()+interval '1 day'")),{code:'42501'});
  const withdraw = async postId => (await db.query(
    'select public.mobio_utility_withdraw($1) as ok', [postId])).rows[0].ok;
  await settings(a);
  assert.equal(await withdraw(id), true);
  assert.equal(await withdraw(id), true, 'same owner must be able to confirm an already committed withdrawal');
  assert.equal(await withdraw('10000000-0000-4000-8000-000000000003'), false);
  assert.equal(await withdraw(null), false);
  await settings(a,false);
  assert.equal(await withdraw(id), false);
  await settings(b);
  assert.equal(await withdraw(id), false);
  assert.equal((await db.query('select id from public.mobio_utility_posts')).rows.length,0);
  const request = ['10000000-0000-4000-8000-000000000010',a,'KE','request',null,'Town C','Town D',
    new Date(Date.now()+86400000).toISOString(),'+254712345678'];
  const publish = async args => (await db.query(
    'select public.mobio_utility_publish($1,$2,$3,$4,$5,$6,$7,$8,$9) as ok', args)).rows[0].ok;
  await settings(a);
  assert.equal(await publish(request), true);
  assert.equal(await publish(request), true, 'exact acknowledgement retry');
  assert.equal((await db.query("select id from public.mobio_utility_my_posts('KE')")).rows.length,1);
  assert.equal(await publish(request.map((v,i) => i === 6 ? 'Different place' : v)), false);
  await settings(b);
  assert.equal(await publish(request), false, 'original session must match current auth');
  assert.equal(await publish(request.map((v,i) => i === 1 ? b : v)), false,
    'other anonymous owner cannot confirm by substituting its actor');
  assert.equal(await publish(request.map((v,i) => i === 0 ?
    '10000000-0000-4000-8000-000000000011' : v)), false,
    'a pending intent cannot create a post using a replacement session');
  await settings(a,false);
  assert.equal(await publish(request), false, 'verified users cannot publish');
  await settings(a);
  assert.equal(await withdraw(request[0]), true);
  assert.equal(await publish(request), true, 'exact retry must not republish a withdrawn post');
  assert.equal((await db.query("select id from public.mobio_utility_my_posts('KE')")).rows.length,0);
  assert.equal(await publish(request.map((v,i) => i === 0 ? null : v)), false);
  await db.exec('reset role; set role anon');
  await assert.rejects(db.query('select id from public.mobio_utility_posts'),{code:'42501'});
  await assert.rejects(publish(request),{code:'42501'});
  console.log('31 Mobio Utility SQL checks passed on isolated PGlite PostgreSQL 17; synthetic auth claims, no hosted service.');
} finally { await db.close(); }
