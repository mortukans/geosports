// Release a version that is PENDING_DEVELOPER_RELEASE (manual release) to the App Store.
//   node tools/asc/release.mjs 1.0.0
import { asc } from './client.mjs';
const ver = process.argv[2];
const v = (await asc('GET', `/apps/6845632962/appStoreVersions?filter[platform]=IOS&filter[versionString]=${ver}`)).data[0];
if (v?.attributes.appStoreState !== 'PENDING_DEVELOPER_RELEASE') throw new Error(`${ver}: ${v?.attributes.appStoreState}`);
await asc('POST', '/appStoreVersionReleaseRequests', { data: { type: 'appStoreVersionReleaseRequests',
  relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: v.id } } } } });
await new Promise((r) => setTimeout(r, 5000));
const after = (await asc('GET', `/appStoreVersions/${v.id}`)).data.attributes.appStoreState;
console.log(`${ver} release requested → ${after}`);
