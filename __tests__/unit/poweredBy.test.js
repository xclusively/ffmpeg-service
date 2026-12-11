// Sonar S5689: Express sends `X-Powered-By: Express` unless it is switched off.
const fs = require('fs');
const path = require('path');
const express = require('express');
const request = require('supertest');

describe('X-Powered-By', () => {
  it('index.js switches it off right after creating the app', () => {
    const src = fs.readFileSync(path.join(__dirname, '../../index.js'), 'utf8');
    const created = src.indexOf('const app = express();');
    const disabled = src.indexOf("app.disable('x-powered-by');");
    const firstUse = src.indexOf('app.use(');
    expect(created).toBeGreaterThan(-1);
    expect(disabled).toBeGreaterThan(created);
    expect(disabled).toBeLessThan(firstUse);
  });

  it('an app set up the same way sends no X-Powered-By header', async () => {
    const app = express();
    app.disable('x-powered-by');
    app.get('/health', (req, res) => res.json({ status: 'ok' }));
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
    expect(res.headers['x-powered-by']).toBeUndefined();
  });
});
