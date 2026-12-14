// Attach a build to the 1.0.0 version, queue both Season Ticket subscriptions, submit for App Review.
//   node tools/asc/submit.mjs <buildNumber>
import { asc } from './client.mjs';
const APP_ID = '6845632962';
const buildNo = process.argv[2];
if (!buildNo) throw new Error('usage: submit.mjs <buildNumber>');

const vers = await asc('GET', `/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&limit=5`);
const v = vers.data.find(x => x.attributes.versionString === '1.0.0');
console.log('version', v.id, v.attributes.appStoreState);

const b = await asc('GET', `/builds?filter[app]=${APP_ID}&filter[version]=${buildNo}&limit=1`);
const build = b.data[0];
if (build?.attributes.processingState !== 'VALID') throw new Error(`build ${buildNo}: ${build?.attributes.processingState}`);
await asc('PATCH', `/appStoreVersions/${v.id}/relationships/build`, { data: { type: 'builds', id: build.id } });
console.log('attached build', buildNo);

for (const id of ['6846216819', '6846218584']) {
  try {
    await asc('POST', '/subscriptionSubmissions', { data: { type: 'subscriptionSubmissions',
      relationships: { subscription: { data: { type: 'subscriptions', id } } } } });
    console.log('subscription queued', id);
  } catch (e) { console.log('subscription', id, 'ERR', String(e.message).slice(0, 300)); }
}

const open = await asc('GET', `/reviewSubmissions?filter[app]=${APP_ID}&filter[state]=READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW&limit=5`);
if (open.data.length) { console.log('existing submission', open.data.map(s => s.id + ' ' + s.attributes.state)); process.exit(0); }
const sub = await asc('POST', '/reviewSubmissions', { data: { type: 'reviewSubmissions', attributes: { platform: 'IOS' },
  relationships: { app: { data: { type: 'apps', id: APP_ID } } } } });
await asc('POST', '/reviewSubmissionItems', { data: { type: 'reviewSubmissionItems', relationships: {
  reviewSubmission: { data: { type: 'reviewSubmissions', id: sub.data.id } },
  appStoreVersion: { data: { type: 'appStoreVersions', id: v.id } } } } });
const done = await asc('PATCH', `/reviewSubmissions/${sub.data.id}`, { data: { type: 'reviewSubmissions', id: sub.data.id, attributes: { submitted: true } } });
console.log('submitted', done.data.attributes.state);
