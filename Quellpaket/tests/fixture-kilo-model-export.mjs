// Stand-in for "kilo export <session>" in the chat-to-worker tests.
import assert from 'node:assert/strict';
const [command, sessionID] = process.argv.slice(2);
assert.equal(command, 'export');
assert.equal(sessionID, 'ses_fixture');
const model = { providerID: 'lmstudio', modelID: 'coder-fast' };
console.log(JSON.stringify({ info: { id: sessionID }, messages: [
  { info: { id: 'msg_user', sessionID, role: 'user', model } },
  { info: { id: 'msg_answer', sessionID, role: 'assistant', parentID: 'msg_user', ...model } },
] }));
