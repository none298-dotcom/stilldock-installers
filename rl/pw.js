// Real Chrome (headed, on the Xvfb display) as the buyer's system browser. Usage: node pw.js <url> <outdir> <submit:0|1>
// The checkout address is the one the app opened. The promotion code goes in the way the website's own code box passes it (the referral parameter).
const { chromium } = require('playwright')
const fs = require('fs')
const [url, outdir, submit] = process.argv.slice(2)
const CODE = process.env.RL_PROMO, EMAIL = process.env.RL_EMAIL
const t0 = Date.now(); const el = () => ((Date.now() - t0) / 1000).toFixed(1)
const log = (m) => { const s = `[chrome ${el()}s] ${m}`; console.log(s); fs.appendFileSync(outdir + '/chrome-log.txt', s + '\n') }
const sleep = (ms) => new Promise(r => setTimeout(r, ms))
;(async () => {
  const ctx = await chromium.launchPersistentContext('/tmp/pw-profile', { channel: 'chrome', headless: false, viewport: null, args: ['--window-size=860,900', '--window-position=700,30', '--no-first-run', '--no-default-browser-check'] })
  const page = ctx.pages()[0] || await ctx.newPage()
  const snap = async (n) => { await page.screenshot({ path: `${outdir}/chrome-${n}.png` }).catch(e => log('shot fail ' + n)); log('shot ' + n) }
  // 1. the address exactly as the app opened it
  await page.goto(url, { waitUntil: 'domcontentloaded' }).catch(e => log('goto error ' + e.message))
  await sleep(3000); await snap('1-app-address-3s')
  const ready = await page.waitForSelector('#checkout-form:not([hidden])', { timeout: 25000 }).then(() => true).catch(() => false)
  log('payment form shown (app address, no code): ' + ready)
  if (ready) { await sleep(2500); await snap('2-app-address-form') ; log('price: ' + await page.textContent('#checkout-price').catch(() => '?')) }
  // 2. with the referral code (a free order goes to Stripe's hosted page that asks only for the email)
  // the Worker refuses a code together with the welcome offer, so the offer flag is left out of the coded address
  const u2 = url.replace(/&offer=1/, '') + '&referral=' + encodeURIComponent(CODE)
  await page.goto(u2, { waitUntil: 'domcontentloaded' }).catch(e => log('goto2 error ' + e.message))
  for (let i = 0; i < 12; i++) { await sleep(1500); if (/checkout\.stripe\.com/.test(page.url())) break }
  log('now on host: ' + new URL(page.url()).host)
  await sleep(4000); await snap('3-hosted-or-page')
  if (!/checkout\.stripe\.com/.test(page.url())) { log('did not reach the hosted page; body text: ' + (await page.innerText('body').catch(() => '')).slice(0, 400).replace(/\n+/g, ' | ')); await ctx.close(); return }
  const inputs = await page.$$eval('input,button,select', els => els.map(e => `${e.tagName}:${e.type || ''}:${e.name || e.id || ''}:${(e.innerText || e.placeholder || e.getAttribute('aria-label') || '').slice(0, 40)}:${e.disabled ? 'disabled' : ''}`))
  log('controls: ' + JSON.stringify(inputs))
  log('page text: ' + (await page.innerText('body').catch(() => '')).slice(0, 700).replace(/\n+/g, ' | ').split(CODE).join('[code]'))
  const email = page.getByPlaceholder('you@example.com')
  await email.waitFor({ timeout: 15000 }).catch(() => log('no email field'))
  await email.fill(EMAIL).catch(() => {}); await sleep(800)
  await snap('4-email-entered')
  if (process.env.RL_SUBMIT !== '1') { log('SUBMIT=0: stopping before the button'); await ctx.close(); return }
  const btn = page.getByRole('button', { name: 'Subscribe', exact: true })
  if (!(await btn.count())) { log('no submit button found'); await snap('5-nobutton'); await ctx.close(); return }
  log('clicking the submit button ONCE'); await btn.click()
  for (let i = 0; i < 30; i++) { await sleep(1000); if (/stilldock\.com\/(.*\/)?thanks/.test(page.url())) break }
  log('after submit on host: ' + new URL(page.url()).host + new URL(page.url()).pathname)
  await sleep(3000); await snap('5-after-submit')
  await sleep(8000); await snap('6-after-submit-11s')
  await ctx.close()
})().catch(e => { log('FATAL ' + e.message); process.exit(1) })
