// Create (or reuse) an App Store version, set "What's New", attach a build, submit for App Review.
// Released automatically once approved.   node tools/asc/submit-update.mjs <version> <buildNumber>
import { asc } from './client.mjs';
const APP_ID = '6845632962';
const [versionString, buildNo] = process.argv.slice(2);
if (!versionString || !buildNo) throw new Error('usage: submit-update.mjs <version> <buildNumber>');
const WHATS_NEW = {   // edit per release; locales without an entry use en-US
  'en-US': "Christmas Specials are here: three free bundles of festive sporting history, open until 6 January. Find the longest NFL game, the first football derby and Santa's own football club. Plus fixes: Today moves on to the new Matchday at midnight, and daily reminders work with every phone calendar.",
};

const vers = await asc('GET', `/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&limit=10`);
let v = vers.data.find(x => x.attributes.versionString === versionString);
if (!v) {
  v = (await asc('POST', '/appStoreVersions', { data: { type: 'appStoreVersions',
    attributes: { platform: 'IOS', versionString, releaseType: 'AFTER_APPROVAL' },
    relationships: { app: { data: { type: 'apps', id: APP_ID } } } } })).data;
  console.log('created version', versionString);
}
console.log('version', v.id, v.attributes.appStoreState);

const locs = await asc('GET', `/appStoreVersions/${v.id}/appStoreVersionLocalizations?limit=50`);
for (const l of locs.data) {
  const text = WHATS_NEW[l.attributes.locale] ?? WHATS_NEW['en-US'];
  await asc('PATCH', `/appStoreVersionLocalizations/${l.id}`, { data: { type: 'appStoreVersionLocalizations', id: l.id, attributes: { whatsNew: text } } });
  console.log('whatsNew', l.attributes.locale);
}

const b = await asc('GET', `/builds?filter[app]=${APP_ID}&filter[version]=${buildNo}&filter[preReleaseVersion.version]=${versionString}&limit=1`);
const build = b.data[0];
if (build?.attributes.processingState !== 'VALID') throw new Error(`build ${buildNo}: ${build?.attributes.processingState}`);
await asc('PATCH', `/appStoreVersions/${v.id}/relationships/build`, { data: { type: 'builds', id: build.id } });
console.log('attached build', buildNo);

const open = await asc('GET', `/reviewSubmissions?filter[app]=${APP_ID}&filter[state]=READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW&limit=5`);
let subId = open.data[0]?.id;
if (!subId) subId = (await asc('POST', '/reviewSubmissions', { data: { type: 'reviewSubmissions', attributes: { platform: 'IOS' },
  relationships: { app: { data: { type: 'apps', id: APP_ID } } } } })).data.id;
await asc('POST', '/reviewSubmissionItems', { data: { type: 'reviewSubmissionItems', relationships: {
  reviewSubmission: { data: { type: 'reviewSubmissions', id: subId } },
  appStoreVersion: { data: { type: 'appStoreVersions', id: v.id } } } } });
const done = await asc('PATCH', `/reviewSubmissions/${subId}`, { data: { type: 'reviewSubmissions', id: subId, attributes: { submitted: true } } });
console.log('submitted', done.data.attributes.state);
