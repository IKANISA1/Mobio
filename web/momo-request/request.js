const phoneSyntax = /^(?:\+[1-9][0-9]{6,14}|[0-9]{6,14})$/;
const menuSyntax = /^(?:\*[0-9]+(?:\*[0-9]+)*|#[0-9]{3,6}(?:\*[0-9]+)*)#$/;

export function parseRequest(fragment, countries) {
  if (!fragment.startsWith('#') || fragment.length > 125) return null;
  const fields = new URLSearchParams(fragment.slice(1));
  if ([...fields].length !== 5 ||
      ['v', 'cc', 'cur', 'to', 'amount'].some(key => fields.getAll(key).length !== 1) ||
      fields.get('v') !== '2') return null;
  const country = fields.get('cc');
  const payee = fields.get('to');
  const amount = fields.get('amount');
  if (!/^[A-Z]{2}$/.test(country) || !Object.hasOwn(countries, country) ||
      !phoneSyntax.test(payee)) return null;
  const metadata = countries[country];
  if (!metadata || typeof metadata.label !== 'string' || metadata.currency !== fields.get('cur') || !/^[A-Z]{3}$/.test(metadata.currency) ||
      !Number.isInteger(metadata.decimals) || metadata.decimals < 0 || metadata.decimals > 3) return null;
  const decimals = metadata.decimals === 0 ? '' : `(?:\\.[0-9]{1,${metadata.decimals}})?`;
  if (!new RegExp(`^(?:0|[1-9][0-9]{0,8})${decimals}$`).test(amount) ||
      !/[1-9]/.test(amount)) return null;
  return { country, label: metadata.label, currency: metadata.currency, number: payee, amount };
}

export function operatorsForCountry(catalog, country) {
  if (catalog?.basis !== 'operator_documented_not_tested_on_device' ||
      !Array.isArray(catalog.operators)) return [];
  return catalog.operators.filter(row => row?.iso === country &&
    ['wallet_menu', 'guided_transfer_menu'].includes(row.kind) &&
    typeof row.brand === 'string' && typeof row.operator === 'string' &&
    typeof row.menu === 'string' && row.menu.length <= 48 && menuSyntax.test(row.menu));
}

if (typeof document !== 'undefined') {
  const byId = id => document.getElementById(id);
  const read = async name => {
    const result = await fetch('/assets/assets/utility/' + name + '.json', {credentials: 'omit'});
    if (!result.ok) throw new Error('directory unavailable');
    return result.json();
  };
  const metadata = read('payment_countries');
  const catalog = read('operator_menus').catch(() => null);
  let render = 0;
  const dial = byId('dial');
  function disableDial() { dial.hidden = true; dial.removeAttribute('href'); }
  async function show() {
    const current = ++render;
    byId('request').hidden = true;
    disableDial();
    byId('error').hidden = false;
    byId('error').textContent = 'Checking the payment request…';
    try {
      const value = parseRequest(location.hash, await metadata);
      if (current !== render) return;
      if (!value) {
        byId('error').textContent = 'This request link is incomplete or invalid. Ask the sender for a new one.';
        return;
      }
      byId('error').hidden = true;
      byId('request').hidden = false;
      byId('status').textContent = '';
      byId('number').textContent = value.number;
      byId('amount').textContent = value.amount;
      byId('currency').textContent = value.currency;
      byId('country').textContent = value.label;
      const copy = (datum, label) => async () => {
        try {
          await navigator.clipboard.writeText(datum);
          byId('status').textContent = label + ' copied.';
        } catch {
          byId('status').textContent = 'Could not copy. Select the text to copy it manually.';
        }
      };
      byId('copy-number').onclick = copy(value.number, 'Number');
      byId('copy-amount').onclick = copy(value.amount, 'Amount');
      const selector = byId('operator');
      selector.replaceChildren(new Option('Choose an operator', ''));
      selector.disabled = true;
      selector.onchange = null;
      byId('menu').textContent = 'Use your wallet’s mobile money menu.';
      const operators = operatorsForCountry(await catalog, value.country);
      if (current !== render) return;
      selector.disabled = operators.length === 0;
      if (operators.length === 0) {
        byId('menu').textContent = 'No wallet menu is verified here. You can still use your operator’s own menu or app.';
      }
      for (const [i, row] of operators.entries()) {
        selector.append(new Option(row.brand + ' · ' + row.operator, String(i)));
      }
      selector.onchange = () => {
        disableDial();
        const menu = selector.value === '' ? null : operators[Number(selector.value)];
        byId('menu').textContent = menu
          ? 'Dial ' + menu.menu + ' on the correct SIM and follow the operator’s prompts.'
          : 'Use your wallet’s mobile money menu.';
        if (menu && /Android/i.test(navigator.userAgent)) {
          dial.href = 'tel:' + encodeURIComponent(menu.menu);
          dial.hidden = false;
        }
      };
    } catch {
      if (current === render) byId('error').textContent = 'This page could not load the payment directory. Ask the sender to share the details as text.';
    }
  }
  show();
  window.addEventListener('hashchange', show);
}
