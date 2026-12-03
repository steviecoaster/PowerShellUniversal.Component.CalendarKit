const { test, afterEach } = require('node:test');
const assert = require('node:assert/strict');
const { JSDOM } = require('jsdom');
const babel = require('@babel/core');
const fs = require('node:fs');

const dom = new JSDOM('<!doctype html><html><body></body></html>', { url: 'http://localhost' });
global.window = dom.window;
global.document = dom.window.document;
global.navigator = dom.window.navigator;
global.HTMLElement = dom.window.HTMLElement;
global.Element = dom.window.Element;
global.Node = dom.window.Node;
global.MutationObserver = dom.window.MutationObserver;
global.getComputedStyle = dom.window.getComputedStyle;
global.requestAnimationFrame = callback => setTimeout(callback, 0);
global.cancelAnimationFrame = clearTimeout;
window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} });
global.ResizeObserver = class { observe() {} disconnect() {} };
global.IS_REACT_ACT_ENVIRONMENT = true;

const React = require('react');
const { render, screen, fireEvent, waitFor, cleanup, within, act } = require('@testing-library/react');
global.react = React;
const appTheme = {
  palette: {
    background: { paper: '#ffffff', default: '#eeeeee' },
    text: { primary: '#111111', secondary: '#555555' },
    primary: { main: '#1976d2', light: '#90caf9', contrastText: '#ffffff' },
    error: { main: '#d32f2f', contrastText: '#ffffff' },
    warning: { main: '#ed6c02' },
    action: { selected: 'rgba(0, 0, 0, 0.08)' },
    divider: '#dddddd'
  },
  typography: { fontFamily: 'Arial, sans-serif' }
};
const ThemeContext = React.createContext(appTheme);
const ThemedTypography = ({ text, id, sx, className }) => {
  const theme = React.useContext(ThemeContext);
  if (typeof sx !== 'function') return React.createElement('h2', { id }, text);
  const styles = sx(theme);
  const selector = '& ~ .ck-psu-scheduler .ck-root';
  const tokens = Object.entries(styles[selector]).map(([key, value]) => `${key}: ${value};`).join('');
  return React.createElement(React.Fragment, null,
    React.createElement('style', null, `#${id} ~ .ck-psu-scheduler .ck-root { ${tokens} }`),
    React.createElement('span', { id, className, style: { display: styles.display } }));
};
const passthrough = ({ children }) => React.createElement('div', null, children);
global.UniversalDashboard = {
  components: [
    { type: 'mu-paper', component: passthrough },
    { type: 'mu-button', component: ({ text, onClick }) => React.createElement('button', { type: 'button', onClick }, text) },
    { type: 'mu-typography', component: ThemedTypography },
    { type: 'mu-select', component: ({ label, value, options, onChange }) => React.createElement('label', null, label,
      React.createElement('select', { value, onChange: event => onChange(event.target.value) },
        options.map(option => React.createElement('option', { key: option.value, value: option.value }, option.name)))) },
    { type: 'mu-checkbox', component: ({ label, checked, onChange }) => React.createElement('label', null,
      React.createElement('input', { type: 'checkbox', checked, onChange: event => onChange(event.target.checked) }), label) },
    { type: 'mu-icon-button', component: React.memo(
      ({ aria, onClick, disabled }) => React.createElement('button', { onClick, disabled, 'aria-label': aria['aria-label'] }),
      (previous, next) => previous.__version === next.__version
    ) },
    { type: 'mu-textbox', component: passthrough },
    { type: 'mu-divider', component: passthrough },
    { type: 'mu-tabs', component: passthrough }
  ]
};

require.extensions['.jsx'] = (module, filename) => {
  const source = fs.readFileSync(filename, 'utf8');
  const result = babel.transformSync(source, {
    filename,
    configFile: false,
    presets: [
      [require.resolve('@babel/preset-env'), { targets: { node: 'current' } }],
      require.resolve('@babel/preset-react')
    ]
  });
  module._compile(result.code, filename);
};

const { CalendarKitCalendar } = require('../Components/calendar-kit.jsx');
const WrappedCalendarKitCalendar = require('../Components/calendar-kit.jsx').default;
const { ManagedCalendar } = require('../Components/managed-calendar.jsx');
const { Dialog } = require('../Components/psu-dialog.jsx');
afterEach(cleanup);

test('app-controlled calendar shows an empty Default calendar and toggles its events locally', async () => {
  const props = {
    id: 'default-calendar-test',
    calendars: [{ id: 'default', label: 'Default', color: '#1565c0', active: true }],
    activeCalendarId: 'default'
  };
  const { rerender } = render(React.createElement(CalendarKitCalendar, props));
  const checkbox = await screen.findByRole('checkbox', { name: 'Default' });
  assert.equal(checkbox.checked, true);
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  rerender(React.createElement(CalendarKitCalendar, {
    ...props,
    initialEvents: [{
      id: 'delivery', calendarId: 'default', title: 'Shop delivery',
      start, end: new Date(start.getTime() + 3600000)
    }]
  }));
  await screen.findByRole('button', { name: /Shop delivery,/ });
  fireEvent.click(checkbox);
  await waitFor(() => assert.equal(screen.queryByRole('button', { name: /Shop delivery,/ }), null));
  assert.equal(checkbox.checked, false);
  fireEvent.click(checkbox);
  await screen.findByRole('button', { name: /Shop delivery,/ });
});

test('app palette and typography update live without overriding explicit presets', async () => {
  const source = { current: null };
  const changedTheme = {
    ...appTheme,
    palette: {
      ...appTheme.palette,
      background: { paper: '#142536', default: '#102030' },
      text: { primary: '#fafafa', secondary: '#cccccc' },
      primary: { main: '#ffaa55', light: '#ffcc99', contrastText: '#111111' }
    },
    typography: { fontFamily: 'Georgia, serif' }
  };
  const content = (theme, settings = true) => React.createElement(ThemeContext.Provider, { value: theme },
    React.createElement('div', { ref: source },
      React.createElement(CalendarKitCalendar, { id: 'app-palette' }),
      React.createElement(CalendarKitCalendar, { id: 'preset-palette', theme: 'vivid' }),
      settings && React.createElement(Dialog, {
        id: 'open-app-settings', title: 'Calendar settings', themeSourceRef: source, onClose() {}
      })));
  const { container, rerender } = render(content(appTheme, false));
  rerender(content(appTheme));
  const root = container.querySelector('#app-palette .ck-root');
  const preset = container.querySelector('#preset-palette .ck-root');
  const overlay = container.querySelector('.ud-calendar-overlay');
  assert.equal(getComputedStyle(root).getPropertyValue('--ck-primary'), '#1976d2');
  assert.equal(getComputedStyle(root).getPropertyValue('--ck-background'), '#eeeeee');
  assert.equal(getComputedStyle(root).getPropertyValue('--ck-font'), 'Arial, sans-serif');
  assert.equal(preset.getAttribute('data-ck-theme'), 'vivid');
  assert.equal(container.querySelector('#preset-palette-app-theme'), null);
  const presetPrimary = getComputedStyle(preset).getPropertyValue('--ck-primary');
  assert.notEqual(presetPrimary, '#1976d2');
  rerender(content(changedTheme));
  await waitFor(() => {
    assert.equal(getComputedStyle(root).getPropertyValue('--ck-background'), '#102030');
    assert.equal(getComputedStyle(root).getPropertyValue('--ck-muted'), 'color-mix(in srgb, #fafafa 5%, #102030)');
    assert.equal(getComputedStyle(root).getPropertyValue('--ck-accent'), 'color-mix(in srgb, #ffaa55 12%, #102030)');
    assert.equal(getComputedStyle(root).getPropertyValue('--ck-font'), 'Georgia, serif');
    assert.equal(overlay.style.getPropertyValue('--ck-primary'), '#ffaa55');
  });
  assert.equal(getComputedStyle(preset).getPropertyValue('--ck-primary'), presetPrimary);
});

test('settings dialogs use the scheduler theme and retain keyboard dismissal', () => {
  const source = document.createElement('div');
  source.innerHTML = '<div class="ck-root" style="--ck-background: #123456; --ck-foreground: #abcdef; --ck-primary: #456789; font-family: sans-serif"></div>';
  document.body.appendChild(source);
  let closed = false;
  const { container } = render(React.createElement(Dialog, {
    id: 'settings-theme', title: 'Calendar settings',
    themeSourceRef: { current: source }, onClose: () => { closed = true; }
  }, React.createElement('button', { type: 'button' }, 'Close')));
  const overlay = container.querySelector('.ud-calendar-overlay');
  assert.equal(overlay.style.getPropertyValue('--ck-background'), '#123456');
  assert.equal(overlay.style.getPropertyValue('--ck-primary'), '#456789');
  assert.equal(overlay.style.fontFamily, 'sans-serif');
  assert.ok(screen.getByRole('dialog', { name: 'Calendar settings' }));
  fireEvent.keyDown(screen.getByRole('button', { name: 'Close' }), { key: 'Escape' });
  assert.equal(closed, true);
  source.remove();
});

test('calendar tracks PSU light and dark theme changes', async () => {
  const original = document.documentElement.getAttribute('data-theme');
  document.documentElement.setAttribute('data-theme', 'dark');
  try {
    const { container, unmount } = render(React.createElement(React.Fragment, null,
      React.createElement(CalendarKitCalendar, { id: 'host-theme-one' }),
      React.createElement(CalendarKitCalendar, { id: 'host-theme-two' })));
    const roots = [...container.querySelectorAll('.ck-root')];
    assert.equal(roots.length, 2);
    roots.forEach(root => assert.equal(root.getAttribute('data-ck-mode'), 'dark'));
    await act(async () => document.documentElement.setAttribute('data-theme', 'light'));
    await waitFor(() => roots.forEach(root => assert.equal(root.getAttribute('data-ck-mode'), 'light')));
    await act(async () => document.documentElement.setAttribute('data-theme', 'dark'));
    await waitFor(() => roots.forEach(root => assert.equal(root.getAttribute('data-ck-mode'), 'dark')));
    await act(async () => document.documentElement.removeAttribute('data-theme'));
    await waitFor(() => roots.forEach(root => assert.equal(root.getAttribute('data-ck-mode'), null)));
    unmount();
  } finally {
    if (original === null) document.documentElement.removeAttribute('data-theme');
    else document.documentElement.setAttribute('data-theme', original);
  }
});

test('open settings dialog updates when the scheduler theme changes', async () => {
  const source = document.createElement('div');
  source.innerHTML = '<div class="ck-root" data-ck-mode="light" style="--ck-background: #ffffff; color-scheme: light"></div>';
  document.body.appendChild(source);
  try {
    const { container } = render(React.createElement(Dialog, {
      id: 'dynamic-theme', title: 'Calendar settings',
      themeSourceRef: { current: source }, onClose() {}
    }));
    const overlay = container.querySelector('.ud-calendar-overlay');
    const root = source.querySelector('.ck-root');
    assert.equal(overlay.style.getPropertyValue('--ck-background'), '#ffffff');
    assert.equal(overlay.style.colorScheme, 'light');
    await act(async () => {
      root.style.setProperty('--ck-background', '#101010');
      root.style.colorScheme = 'dark';
      root.setAttribute('data-ck-mode', 'dark');
    });
    await waitFor(() => assert.equal(overlay.style.getPropertyValue('--ck-background'), '#101010'));
    assert.equal(overlay.style.colorScheme, 'dark');
  } finally {
    source.remove();
  }
});

test('switches views and preserves event IDs across create, update and delete', async () => {
  const created = [];
  const updated = [];
  const deleted = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'test',
    defaultView: 'week',
    onEventAdd: event => created.push(event),
    onEventUpdate: event => updated.push(event),
    onEventDelete: event => deleted.push(event)
  }));
  fireEvent.click(screen.getByRole('button', { name: 'Month', pressed: false }));
  assert.equal(screen.getByRole('button', { name: 'Month', pressed: true }).getAttribute('aria-pressed'), 'true');
  assert.ok(screen.getByRole('button', { name: 'Month', pressed: true }).closest('.ck-psu-scheduler'));
  fireEvent.click(screen.getByRole('button', { name: 'Week', pressed: false }));

  fireEvent.click(screen.getByRole('button', { name: 'Create', exact: true }));
  const addDialog = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.change(within(addDialog).getByLabelText('Add title'), { target: { value: 'Integration test' } });
  fireEvent.click(within(addDialog).getByRole('button', { name: 'Save' }));
  await waitFor(() => assert.equal(created.length, 1));
  assert.ok(created[0].id);
  const eventButton = await screen.findByRole('button', { name: /Integration test,/ });
  fireEvent.click(eventButton);
  fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Edit' }));
  const editDialog = await screen.findByRole('dialog', { name: 'Edit Event' });
  fireEvent.change(within(editDialog).getByLabelText('Add title'), { target: { value: 'Updated test' } });
  fireEvent.change(within(editDialog).getByLabelText('Location'), { target: { value: 'Conference room' } });
  fireEvent.change(within(editDialog).getByLabelText('Description'), { target: { value: 'Native editor details' } });
  fireEvent.click(within(editDialog).getByRole('button', { name: 'Save Changes' }));
  await waitFor(() => assert.equal(updated.length, 1));
  assert.equal(updated[0].id, created[0].id);
  assert.equal(updated[0].location, 'Conference room');
  assert.equal(updated[0].description, 'Native editor details');
  fireEvent.click(await screen.findByRole('button', { name: /Updated test,/ }));
  fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Delete' }));
  await waitFor(() => assert.equal(deleted.length, 1));
  assert.equal(deleted[0].id, created[0].id);
});

test('native recurring event deletion updates the series instead of deleting it', async () => {
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  const updated = [];
  const deleted = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'recurring',
    initialEvents: [{ id: 'series', title: 'Weekly event', start: start.toISOString(),
      end: new Date(start.getTime() + 3600000).toISOString(),
      recurrence: { freq: 'WEEKLY', until: new Date(start.getTime() + 30 * 86400000).toISOString(), exdates: [] } }],
    onEventUpdate: event => updated.push(event),
    onEventDelete: event => deleted.push(event)
  }));
  fireEvent.click(await screen.findByRole('button', { name: /Weekly event,/ }));
  fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Delete' }));
  await waitFor(() => assert.equal(updated.length, 1));
  assert.equal(updated[0].id, 'series');
  assert.equal(updated[0].recurrence.exdates.length, 1);
  assert.equal(deleted.length, 0);
});

test('native view switcher remains available in read-only and localizes labels', () => {
  render(React.createElement(CalendarKitCalendar, {
    id: 'readonly-french', readOnly: true, locale: 'fr', defaultView: 'agenda'
  }));
  assert.ok(screen.getByRole('button', { name: 'Agenda', pressed: true }));
  const month = screen.getByRole('button', { name: 'Mois', pressed: false });
  fireEvent.click(month);
  assert.equal(month.getAttribute('aria-pressed'), 'true');
});

test('applies server-pushed events without invoking user callbacks', async () => {
  const added = [];
  const setState = [];
  const initial = [];
  const common = { id: 'push', initialEvents: initial, onEventAdd: event => added.push(event), setState: value => setState.push(value) };
  const { rerender } = render(React.createElement(CalendarKitCalendar, common));
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  const event = { id: 'pushed', title: 'Pushed event', start: start.toISOString(), end: new Date(start.getTime() + 3600000).toISOString() };
  rerender(React.createElement(CalendarKitCalendar, { ...common, addEvent: event }));
  await screen.findByRole('button', { name: /Pushed event,/ });
  assert.equal(added.length, 0);
  assert.ok(setState.some(value => value.addEvent === null));
  rerender(React.createElement(CalendarKitCalendar, { ...common, setEvents: [] }));
  await waitFor(() => assert.equal(screen.queryByRole('button', { name: /Pushed event,/ }), null));
  assert.ok(setState.some(value => value.setEvents === null));
});

test('PSU wrapper consumes pushed updates once and exposes the latest state', async () => {
  let subscriber;
  let postedState;
  Object.assign(global.UniversalDashboard, {
    subscribe: (_id, callback) => { subscriber = callback; return callback; },
    unsubscribe() {},
    post: (_url, data, callback) => { postedState = data; callback({}); },
    publish() {}
  });
  render(React.createElement(WrappedCalendarKitCalendar, { id: 'wrapped', initialEvents: [] }));
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  const event = { id: 'pushed', title: 'Wrapped push', start, end: new Date(start.getTime() + 3600000) };
  await act(async () => subscriber(null, { type: 'setState', state: { addEvent: event } }));
  await screen.findByRole('button', { name: /Wrapped push,/ });
  await act(async () => subscriber(null, { type: 'requestState', requestId: 'test' }));
  assert.equal(postedState.addEvent, null);
  assert.deepEqual(postedState.events.map(item => item.id), ['pushed']);
});

test('undoing a creation removes the same event ID', async () => {
  const created = [];
  const deleted = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'undo', onEventAdd: event => created.push(event), onEventDelete: event => deleted.push(event)
  }));
  fireEvent.click(screen.getByRole('button', { name: 'Create', exact: true }));
  const dialog = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.change(within(dialog).getByLabelText('Add title'), { target: { value: 'Undo test' } });
  fireEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
  await waitFor(() => assert.equal(created.length, 1));
  fireEvent.click(screen.getByRole('button', { name: 'Undo' }));
  await waitFor(() => assert.equal(deleted.length, 1));
  assert.equal(deleted[0].id, created[0].id);
  assert.equal(screen.queryByRole('button', { name: /Undo test,/ }), null);
});

test('editing preserves seconds and milliseconds', async () => {
  const start = new Date();
  start.setHours(10, 1, 23, 456);
  const end = new Date(start.getTime() + 3600000);
  const updated = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'precision',
    initialEvents: [{ id: 'precise', title: 'Precise time', start, end }],
    onEventUpdate: event => updated.push(event)
  }));
  fireEvent.click(await screen.findByRole('button', { name: /Precise time,/ }));
  fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Edit' }));
  const dialog = await screen.findByRole('dialog', { name: 'Edit Event' });
  fireEvent.change(within(dialog).getByLabelText('Add title'), { target: { value: 'Precise updated' } });
  fireEvent.click(within(dialog).getByRole('button', { name: 'Save Changes' }));
  await waitFor(() => assert.equal(updated.length, 1));
  assert.equal(updated[0].start, start.toISOString());
  assert.equal(updated[0].end, end.toISOString());
});

test('switching a same-day event to all day uses an exclusive next-day end', async () => {
  const added = [];
  render(React.createElement(CalendarKitCalendar, { id: 'all-day', onEventAdd: event => added.push(event) }));
  fireEvent.click(screen.getByRole('button', { name: 'Create', exact: true }));
  const quick = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.change(within(quick).getByLabelText('Add title'), { target: { value: 'All day event' } });
  fireEvent.click(within(quick).getByRole('button', { name: 'More options' }));
  const dialog = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.click(within(dialog).getByRole('switch', { name: 'All Day' }));
  fireEvent.click(within(dialog).getByRole('button', { name: 'Create Event' }));
  await waitFor(() => assert.equal(added.length, 1));
  const start = new Date(`${added[0].start}T12:00:00`);
  const end = new Date(`${added[0].end}T12:00:00`);
  start.setDate(start.getDate() + 1);
  assert.equal(end.getTime(), start.getTime());
  assert.equal(added[0].allDay, true);
});

test('renders view-only events without allowing edits', async () => {
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  const callbacks = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'permissions',
    initialEvents: [{ id: 'readonly', title: 'View only', start, end: new Date(start.getTime() + 3600000), editable: false }],
    editableCalendars: [{ id: 'editable', name: 'Editable' }],
    activeCalendarId: 'editable',
    onEventUpdate: event => callbacks.push(event),
    onEventDelete: event => callbacks.push(event)
  }));
  fireEvent.click(await screen.findByRole('button', { name: /View only,/ }));
  const dialog = await screen.findByRole('dialog');
  assert.equal(within(dialog).queryByRole('button', { name: 'Delete' }), null);
  assert.equal(within(dialog).queryByRole('button', { name: /Edit|Save|Duplicate/ }), null);
  assert.ok(within(dialog).getByText('This event is read-only.'));
  assert.equal(screen.queryByRole('alert'), null);
  assert.equal(screen.queryByText(/Event deleted/i), null);
  fireEvent.click(within(dialog).getByRole('button', { name: 'Close' }));
  await waitFor(() => assert.ok(!screen.queryByRole('dialog')));
  fireEvent.contextMenu(screen.getByRole('button', { name: /View only,/ }));
  assert.equal(screen.queryByRole('menu'), null);
  assert.equal(callbacks.length, 0);
});

test('read-only all-day bookings show staff instructions and leave editable events usable', async () => {
  const start = new Date();
  start.setHours(0, 0, 0, 0);
  render(React.createElement(CalendarKitCalendar, {
    id: 'mixed-bookings', defaultView: 'month',
    initialEvents: [
      { id: 'booking', title: 'Booked appointment', start, allDay: true, editable: false,
        description: 'Staff can cancel or reschedule this booking from Slot Admin.' },
      { id: 'note', title: 'Editable note', start, allDay: true }
    ]
  }));
  const booking = await screen.findByRole('button', { name: /Booked appointment,/ });
  fireEvent.contextMenu(booking);
  assert.equal(screen.queryByRole('menu'), null);
  fireEvent.click(booking);
  const details = await screen.findByRole('dialog', { name: 'Booked appointment' });
  assert.ok(within(details).getByText(/Slot Admin/));
  assert.equal(within(details).queryByRole('button', { name: 'Delete' }), null);
  fireEvent.keyDown(details, { key: 'Escape' });
  await waitFor(() => assert.ok(!screen.queryByRole('dialog')));
  fireEvent.click(screen.getByRole('button', { name: /Editable note,/ }));
  const popup = await screen.findByRole('dialog');
  assert.ok(within(popup).getByRole('button', { name: 'Edit' }));
  assert.ok(within(popup).getByRole('button', { name: 'Delete' }));
});

test('read-only recurring occurrences cannot open native edit or context actions', async () => {
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  render(React.createElement(CalendarKitCalendar, {
    id: 'read-only-series',
    initialEvents: [{ id: 'series', title: 'View-only series', start,
      end: new Date(start.getTime() + 3600000), editable: false,
      recurrence: { freq: 'DAILY', interval: 1 } }]
  }));
  const occurrence = (await screen.findAllByRole('button', { name: /View-only series,/ }))[0];
  assert.notEqual(occurrence.getAttribute('data-ck-event-id'), 'series');
  fireEvent.contextMenu(occurrence);
  assert.equal(screen.queryByRole('menu'), null);
  fireEvent.click(occurrence);
  const details = await screen.findByRole('dialog', { name: 'View-only series' });
  assert.ok(within(details).getByText('This event is read-only.'));
  assert.equal(within(details).queryByRole('button', { name: 'Delete' }), null);
});

test('managed calendars load and persist events through the API', async () => {
  const originalFetch = global.fetch;
  const calls = [];
  let stored = [];
  global.fetch = async (url, options = {}) => {
    calls.push({ url, method: options.method || 'GET' });
    const path = url.replace('/calendarkit', '');
    if (path === '/calendars') {
      return { ok: true, status: 200, json: async () => ({
        canCreate: true, calendars: [{ id: 'default', name: 'Default', color: '#123456', canEdit: true, canManage: true }]
      }) };
    }
    if (path === '/calendars/default/events' && !options.method) {
      return { ok: true, status: 200, json: async () => stored };
    }
    if (path === '/calendars/default/events' && options.method === 'POST') {
      stored = [...stored, JSON.parse(options.body)];
      return { ok: true, status: 201, json: async () => stored[stored.length - 1] };
    }
    if (path.startsWith('/calendars/default/events/') && options.method === 'DELETE') {
      const id = decodeURIComponent(path.split('/').pop());
      stored = stored.filter(event => event.id !== id);
      return { ok: true, status: 204 };
    }
    throw new Error(`Unexpected request: ${options.method || 'GET'} ${path}`);
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'managed-test' }));
    const visibility = await screen.findByRole('checkbox', { name: 'Default' });
    assert.ok(visibility.closest('.ck-psu-scheduler'));
    assert.equal(screen.getByRole('button', { name: 'Calendar settings' }).disabled, false);
    fireEvent.click(await screen.findByRole('button', { name: 'Create', exact: true }));
    const addDialog = await screen.findByRole('dialog', { name: 'New Event' });
    fireEvent.change(within(addDialog).getByLabelText('Add title'), { target: { value: 'Managed test' } });
    fireEvent.click(within(addDialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => assert.equal(stored.length, 1));
    assert.ok(stored[0].id);
    await waitFor(() => assert.ok(calls.filter(call => call.url.endsWith('/events')).length >= 3));
    fireEvent.click(screen.getByRole('checkbox', { name: 'Default' }));
    await waitFor(() => assert.equal(screen.queryByRole('button', { name: /Managed test,/ }), null));
    fireEvent.click(screen.getByRole('checkbox', { name: 'Default' }));
    fireEvent.click(await screen.findByRole('button', { name: /Managed test,/ }));
    fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Delete' }));
    await waitFor(() => assert.equal(stored.length, 0));
    assert.ok(calls.some(call => call.method === 'DELETE'));
    fireEvent.click(screen.getByRole('button', { name: 'Calendar settings' }));
    assert.ok(await screen.findByRole('dialog', { name: 'Calendar settings' }));
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed calendar retains its settings gear and protects app-supplied bookings', async () => {
  const originalFetch = global.fetch;
  const calls = [];
  global.fetch = async (url, options = {}) => {
    calls.push({ url, method: options.method || 'GET' });
    return { ok: true, status: 200, json: async () => url.endsWith('/calendars')
      ? { canCreate: true, calendars: [{ id: 'default', name: 'Default', color: '#123456', canEdit: true, canManage: true }] }
      : [] };
  };
  try {
    const start = new Date();
    start.setHours(10, 0, 0, 0);
    render(React.createElement(ManagedCalendar, {
      id: 'booking-overlay', apiBase: '/butchershop-calendarkit',
      readOnlyEvents: [{ id: 'butchershop-order:1', title: 'Booked order', start, end: new Date(start.getTime() + 3600000) }]
    }));
    await screen.findByRole('checkbox', { name: 'Default' });
    const gear = screen.getByRole('button', { name: 'Calendar settings' });
    assert.equal(gear.disabled, false);
    fireEvent.click(screen.getByRole('checkbox', { name: 'Default' }));
    fireEvent.click(await screen.findByRole('button', { name: /Booked order,/ }));
    const details = await screen.findByRole('dialog');
    assert.equal(within(details).queryByRole('button', { name: 'Delete' }), null);
    assert.ok(within(details).getByText('This event is read-only.'));
    assert.equal(screen.queryByRole('alert'), null);
    assert.equal(calls.some(call => call.method !== 'GET'), false);
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed API scheduling items remain read-only even on an editable calendar', async () => {
  const originalFetch = global.fetch;
  const writes = [];
  const start = new Date();
  start.setHours(10, 0, 0, 0);
  global.fetch = async (url, options = {}) => {
    if (options.method) writes.push(options.method);
    return { ok: true, status: 200, json: async () => url.endsWith('/calendars')
      ? { canCreate: true, calendars: [{ id: 'don', name: "Don's", color: '#123456', canEdit: true, canManage: true }] }
      : [{ id: 'butchershop-order:1', title: 'Confirmed booking', start, end: new Date(start.getTime() + 3600000), editable: false }] };
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'read-only-api-booking' }));
    fireEvent.click(await screen.findByRole('button', { name: /Confirmed booking,/ }));
    const details = await screen.findByRole('dialog');
    assert.equal(within(details).queryByRole('button', { name: 'Delete' }), null);
    assert.ok(within(details).getByText('This event is read-only.'));
    assert.equal(screen.queryByRole('alert'), null);
    assert.equal(writes.length, 0);
  } finally { global.fetch = originalFetch; }
});

test('managed edits send versioned partial patches and recover from conflicts', async () => {
  const originalFetch = global.fetch;
  const now = new Date();
  now.setHours(10, 0, 0, 0);
  let stored = {
    id: 'existing', title: 'Original', start: now.toISOString(),
    end: new Date(now.getTime() + 3600000).toISOString(),
    allDay: false, extendedProps: { nested: { retained: true } },
    description: 'Keep this description', version: 'a'.repeat(32)
  };
  const patches = [];
  let conflict = false;
  let reads = 0;
  global.fetch = async (url, options = {}) => {
    const path = url.replace('/calendarkit', '');
    if (path === '/calendars') {
      return { ok: true, status: 200, json: async () => ({
        canCreate: false, calendars: [{ id: 'default', name: 'Default', color: '#123456', canEdit: true, canManage: false }]
      }) };
    }
    if (path === '/calendars/default/events' && !options.method) {
      reads++;
      return { ok: true, status: 200, json: async () => [stored] };
    }
    if (path === '/calendars/default/events/existing' && options.method === 'PATCH') {
      const patch = JSON.parse(options.body);
      patches.push(patch);
      if (conflict) {
        return { ok: false, status: 409, headers: { get: () => 'application/json' },
          json: async () => ({ error: 'Event changed. Reload and retry.' }) };
      }
      stored = { ...stored, ...patch, version: 'b'.repeat(32) };
      return { ok: true, status: 200, json: async () => stored };
    }
    throw new Error(`Unexpected request: ${options.method || 'GET'} ${path}`);
  };
  const editTitle = async (current, next) => {
    fireEvent.click(await screen.findByRole('button', { name: new RegExp(`${current},`) }));
    fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Edit' }));
    const dialog = await screen.findByRole('dialog', { name: 'Edit Event' });
    fireEvent.change(within(dialog).getByLabelText('Add title'), { target: { value: next } });
    fireEvent.click(within(dialog).getByRole('button', { name: 'Save Changes' }));
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'managed-patch' }));
    await editTitle('Original', 'Updated');
    await waitFor(() => assert.equal(patches.length, 1));
    assert.equal(patches[0].version, 'a'.repeat(32));
    assert.equal(patches[0].title, 'Updated');
    assert.equal(patches[0].description, undefined);
    assert.equal(patches[0].extendedProps, undefined);
    assert.equal(stored.description, 'Keep this description');
    await waitFor(() => assert.ok(reads >= 2));
    await act(async () => { await new Promise(resolve => setTimeout(resolve, 200)); });
    await screen.findByRole('button', { name: /Updated,/ });
    conflict = true;
    await editTitle('Updated', 'Conflicting');
    await waitFor(() => assert.equal(patches.length, 2));
    assert.equal(patches[1].version, 'b'.repeat(32));
    assert.ok(await screen.findByText('Event changed. Reload and retry.'));
    assert.ok(await screen.findByRole('button', { name: /Updated,/ }));
    assert.equal(screen.queryByRole('button', { name: /Conflicting,/ }), null);
  } finally {
    global.fetch = originalFetch;
  }
});

test('native editor rejects creation in a view-only calendar', async () => {
  const callbacks = [];
  render(React.createElement(CalendarKitCalendar, {
    id: 'target-permissions',
    calendars: [{ id: 'edit', label: 'Editable' }, { id: 'view', label: 'View only' }],
    editableCalendars: [{ id: 'edit', name: 'Editable' }],
    activeCalendarId: 'edit',
    onEventAdd: event => callbacks.push(event)
  }));
  fireEvent.click(screen.getByRole('button', { name: 'Create', exact: true }));
  const quick = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.change(within(quick).getByLabelText('Add title'), { target: { value: 'Not allowed' } });
  fireEvent.click(within(quick).getByRole('button', { name: 'More options' }));
  const editor = await screen.findByRole('dialog', { name: 'New Event' });
  fireEvent.change(within(editor).getByLabelText('Calendar'), { target: { value: 'view' } });
  fireEvent.click(within(editor).getByRole('button', { name: 'Create Event' }));
  assert.match((await screen.findByRole('alert')).textContent, /permission/);
  assert.equal(callbacks.length, 0);
  assert.equal(screen.queryByRole('button', { name: /Not allowed,/ }), null);
});

test('managed quick create defaults to the first editable calendar and permits native selection', async () => {
  const originalFetch = global.fetch;
  const posts = [];
  global.fetch = async (url, options = {}) => {
    if (url === '/calendarkit/calendars') {
      return { ok: true, status: 200, json: async () => ({
        canCreate: false, calendars: [
          { id: 'view', name: 'View only', color: '#123456', canEdit: false },
          { id: 'one', name: 'First editable', color: '#123456', canEdit: true },
          { id: 'two', name: 'Second editable', color: '#123456', canEdit: true }
        ]
      }) };
    }
    if (options.method === 'POST') {
      posts.push(url);
      return { ok: true, status: 201, json: async () => JSON.parse(options.body) };
    }
    return { ok: true, status: 200, json: async () => [] };
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'multiple-calendars' }));
    fireEvent.click(await screen.findByRole('button', { name: 'Create', exact: true }));
    assert.equal(screen.queryByLabelText('New events in'), null);
    let quick = await screen.findByRole('dialog', { name: 'New Event' });
    fireEvent.change(within(quick).getByLabelText('Add title'), { target: { value: 'Default destination' } });
    fireEvent.click(within(quick).getByRole('button', { name: 'Save' }));
    await waitFor(() => assert.deepEqual(posts, ['/calendarkit/calendars/one/events']));
    await waitFor(() => assert.equal(screen.queryByRole('dialog', { name: 'New Event' }), null));
    fireEvent.click(screen.getByRole('button', { name: 'Create', exact: true }));
    quick = await screen.findByRole('dialog', { name: 'New Event' });
    fireEvent.change(within(quick).getByLabelText('Add title'), { target: { value: 'Selected destination' } });
    fireEvent.change(within(quick).getByLabelText('Calendar'), { target: { value: 'two' } });
    fireEvent.click(within(quick).getByRole('button', { name: 'Save' }));
    await waitFor(() => assert.deepEqual(posts, [
      '/calendarkit/calendars/one/events', '/calendarkit/calendars/two/events'
    ]));
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed calendars report failed writes and reload persisted events', async () => {
  const originalFetch = global.fetch;
  global.fetch = async (url, options = {}) => {
    if (url === '/calendarkit/calendars') {
      return { ok: true, status: 200, json: async () => ({
        canCreate: false, calendars: [{ id: 'default', name: 'Default', color: '#123456', canEdit: true }]
      }) };
    }
    if (options.method === 'POST') {
      return { ok: false, status: 403, headers: { get: () => 'application/json' },
        json: async () => ({ error: 'Access denied' }) };
    }
    return { ok: true, status: 200, json: async () => [] };
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'managed-failure' }));
    fireEvent.click(await screen.findByRole('button', { name: 'Create', exact: true }));
    const dialog = await screen.findByRole('dialog', { name: 'New Event' });
    fireEvent.change(within(dialog).getByLabelText('Add title'), { target: { value: 'Rejected event' } });
    fireEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    assert.equal((await screen.findByRole('alert')).textContent, 'Access denied');
    await waitFor(() => assert.equal(screen.queryByRole('button', { name: /Rejected event,/ }), null));
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed calendar reports plain-text endpoint errors without a JSON parse error', async () => {
  const originalFetch = global.fetch;
  global.fetch = async () => new Response('Failed to import function: obsolete app page', {
    status: 400, headers: { 'Content-Type': 'text/plain' }
  });
  try {
    render(React.createElement(ManagedCalendar, { id: 'plain-text-error' }));
    const alert = await screen.findByRole('alert');
    assert.equal(alert.textContent, 'Request failed (400). Failed to import function: obsolete app page');
    assert.doesNotMatch(alert.textContent, /Unexpected token/);
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed calendar identifies malformed JSON responses even with a JSON content type', async () => {
  const originalFetch = global.fetch;
  global.fetch = async () => new Response('Failed to import function', {
    status: 400, headers: { 'Content-Type': 'application/json' }
  });
  try {
    render(React.createElement(ManagedCalendar, { id: 'invalid-json-error' }));
    assert.equal((await screen.findByRole('alert')).textContent,
      'Calendar API returned invalid JSON (400). Check the PSU endpoint logs.');
  } finally {
    global.fetch = originalFetch;
  }
});

test('managed calendar queues undo until a pending creation finishes', async () => {
  const originalFetch = global.fetch;
  const calls = [];
  let stored = [];
  let finishCreate;
  global.fetch = async (url, options = {}) => {
    const method = options.method || 'GET';
    calls.push(method);
    if (url === '/calendarkit/calendars') {
      return { ok: true, status: 200, json: async () => ({
        canCreate: false, calendars: [{ id: 'default', name: 'Default', color: '#123456', canEdit: true }]
      }) };
    }
    if (method === 'POST') {
      await new Promise(resolve => { finishCreate = resolve; });
      stored = [JSON.parse(options.body)];
      return { ok: true, status: 201, json: async () => stored[0] };
    }
    if (method === 'DELETE') {
      stored = [];
      return { ok: true, status: 204 };
    }
    return { ok: true, status: 200, json: async () => stored };
  };
  try {
    render(React.createElement(ManagedCalendar, { id: 'managed-queue' }));
    fireEvent.click(await screen.findByRole('button', { name: 'Create', exact: true }));
    const dialog = await screen.findByRole('dialog', { name: 'New Event' });
    fireEvent.change(within(dialog).getByLabelText('Add title'), { target: { value: 'Queued event' } });
    fireEvent.click(within(dialog).getByRole('button', { name: 'Save' }));
    await waitFor(() => assert.equal(typeof finishCreate, 'function'));
    fireEvent.click(screen.getByRole('button', { name: 'Undo' }));
    assert.equal(calls.includes('DELETE'), false);
    await act(async () => finishCreate());
    await waitFor(() => assert.ok(calls.includes('DELETE')));
    await waitFor(() => assert.equal(screen.queryByRole('button', { name: /Queued event,/ }), null));
    assert.equal(stored.length, 0);
  } finally {
    global.fetch = originalFetch;
  }
});
