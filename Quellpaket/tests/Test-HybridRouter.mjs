import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { once } from 'node:events';
import { createModelRouter, validatePool } from '../ModelRouter.mjs';

test('remote device evidence is mandatory before forwarding and is recorded per request', async () => {
  let forwarded = 0;
  const backend = http.createServer(async (req, res) => {
    for await (const _ of req) { /* consume the real HTTP request */ }
    forwarded++;
    res.setHeader('content-type', 'application/json');
    res.end(JSON.stringify({ choices: [{ message: { content: 'REMOTE_READY' } }] }));
  });
  backend.listen(0, '127.0.0.1'); await once(backend, 'listening');
  const profiles = ['coder', 'review'].map(Alias => ({ Alias, RouteId: `shadow-${Alias}`, InstanceId: `owned-${Alias}`,
    ContextLength: 8192, OutputLimit: 2048, SmokeTests: { Chat: 'Passed', ToolCall: 'Passed', ToolResultRoundTrip: 'Passed' } }));
  const config = { SchemaVersion: 2, Status: 'Ready', OperatingMode: 'HybridClient', RemoteDeviceIdentifier: 'bound-host',
    HostInstallationId: 'a'.repeat(32), Profiles: profiles, BackendApiBaseUrl: `http://127.0.0.1:${backend.address().port}/v1` };
  assert.throws(() => validatePool({ ...config, RemoteDeviceIdentifier: '' }), /binding/);
  let observedDevice = null;
  const events = [];
  const router = createModelRouter({ config, configDigest: 'fixture', log: event => events.push(event),
    switchModel: async p => ({ Status: 'Ready', Alias: p.Alias, ModelId: p.InstanceId,
      ContextLength: p.ContextLength, Parallel: 1, DeviceIdentifier: observedDevice }) });
  router.listen(0, '127.0.0.1'); await once(router, 'listening');
  const request = () => fetch(`http://127.0.0.1:${router.address().port}/v1/chat/completions`, {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ model: 'shadow-coder', messages: [{ role: 'user', content: 'synthetic request' }] }) });
  try {
    for (const wrong of [null, 'another-host']) {
      observedDevice = wrong;
      const result = await request();
      assert.equal(result.status, 503); assert.equal((await result.json()).error.code, 'device_verification_failed');
      assert.equal(forwarded, 0);
    }
    observedDevice = 'bound-host';
    const result = await request(); assert.equal(result.status, 200); await result.json();
    assert.equal(forwarded, 1);
    assert.ok(events.some(e => e.event === 'model_switch_ready' && e.operatingMode === 'HybridClient' && e.deviceIdentifier === 'bound-host'));
  } finally {
    router.close(); backend.close(); await Promise.all([once(router, 'close'), once(backend, 'close')]);
  }
});
