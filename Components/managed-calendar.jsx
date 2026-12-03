import React, { Suspense, useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { withComponentFeatures } from 'universal-dashboard';
import { CalendarKitCalendar, serializeEvent } from './calendar-kit';
import { Dialog, DialogButton, getComponent } from './psu-dialog';

const Select = getComponent('mu-select');
const Checkbox = getComponent('mu-checkbox');
const IconButton = getComponent('mu-icon-button');
const Textbox = getComponent('mu-textbox');
const Typography = getComponent('mu-typography');
const Divider = getComponent('mu-divider');
const Tabs = getComponent('mu-tabs');

const grantFields = [
  ['ViewUsers', 'View users'], ['ViewRoles', 'View roles'],
  ['EditUsers', 'Edit users'], ['EditRoles', 'Edit roles'],
  ['ManageUsers', 'Manage users'], ['ManageRoles', 'Manage roles']
];
const emptyReadOnlyEvents = [];

const eventFields = [
  'title', 'start', 'end', 'allDay', 'extendedProps', 'description', 'location',
  'color', 'resourceId', 'type', 'icon', 'draggable', 'resizable', 'attachments',
  'guests', 'reminders', 'place', 'recurrence'
];

const isObject = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const mergeDiff = (previous, next) => {
  const patch = Object.create(null);
  for (const key of new Set([...Object.keys(previous), ...Object.keys(next)])) {
    if (!Object.prototype.hasOwnProperty.call(next, key)) {
      patch[key] = null;
    } else if (isObject(previous[key]) && isObject(next[key])) {
      const nested = mergeDiff(previous[key], next[key]);
      if (Object.keys(nested).length) patch[key] = nested;
    } else if (JSON.stringify(previous[key]) !== JSON.stringify(next[key])) {
      patch[key] = next[key];
    }
  }
  return patch;
};

const eventPatch = (previous, event) => {
  const normalized = value => {
    const serialized = JSON.parse(JSON.stringify(serializeEvent(value)));
    return Object.fromEntries(eventFields.filter(field => field in serialized)
      .map(field => [field, serialized[field]]));
  };
  if (!event.version || event.version !== previous.version) {
    throw new Error('Event changed. Reload and retry.');
  }
  return { ...mergeDiff(normalized(previous), normalized(event)), version: event.version };
};

const blankCalendar = () => ({
  name: '', color: '#1565c0', AllAuthenticatedView: false, AllAuthenticatedEdit: false,
  ViewUsers: [], ViewRoles: [], EditUsers: [], EditRoles: [], ManageUsers: [], ManageRoles: []
});

const calendarForm = (calendar) => {
  const form = { ...blankCalendar(), ...calendar };
  grantFields.forEach(([field]) => { form[field] = (calendar[field] || []).join('\n'); });
  return form;
};

const DeleteCalendarConfirmation = ({ id, name, onDelete, onClose, themeSourceRef }) => {
  const [pending, setPending] = useState(false);
  const [error, setError] = useState('');

  const confirm = async () => {
    if (pending) return;
    setPending(true);
    setError('');
    try {
      await onDelete();
    } catch (failure) {
      setError(failure.message);
      setPending(false);
    }
  };

  return (
    <Dialog id={`${id}-delete-confirmation`} title="Delete calendar" themeSourceRef={themeSourceRef} onClose={() => {
      if (!pending) onClose();
    }}>
      <p>Delete "{name}"? The calendar must have no events.</p>
      {error && <p className="ud-calendar-error" role="alert">{error}</p>}
      <div className="ud-calendar-actions">
        <DialogButton id={`${id}-delete-cancel`} disabled={pending} onClick={onClose}>Cancel</DialogButton>
        <DialogButton id={`${id}-delete-confirm`} primary disabled={pending} onClick={confirm}>
          {pending ? 'Deleting...' : 'Delete'}
        </DialogButton>
      </div>
    </Dialog>
  );
};

export const ManagedCalendar = (props) => {
  const {
    id, defaultView = 'week', weekStartsOn = 0, locale = 'en-US', apiBase = '/calendarkit',
    readOnly = false, height, theme, layout, language, readOnlyEvents = emptyReadOnlyEvents
  } = props || {};
  const [calendars, setCalendars] = useState([]);
  const [events, setEvents] = useState([]);
  const [hidden, setHidden] = useState([]);
  const [canCreate, setCanCreate] = useState(false);
  const [settings, setSettings] = useState(false);
  const [selectedCalendar, setSelectedCalendar] = useState('');
  const [form, setForm] = useState(null);
  const [deleteTarget, setDeleteTarget] = useState(null);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(true);
  const generation = useRef(0);
  const eventWrites = useRef(Promise.resolve());
  const containerRef = useRef(null);

  const request = useCallback(async (path, options = {}) => {
    const response = await fetch(`${apiBase}${path}`, {
      credentials: 'same-origin',
      ...options,
      headers: { ...(options.body ? { 'Content-Type': 'application/json' } : {}), ...options.headers }
    });
    const contentType = response.headers?.get('content-type') || '';
    if (!response.ok && !contentType.includes('application/json')) {
      const details = (await response.text()).trim().slice(0, 500);
      throw new Error(`Request failed (${response.status}).${details ? ` ${details}` : ''}`);
    }
    if (response.status === 204) return null;
    let body;
    try {
      body = await response.json();
    } catch (failure) {
      if (failure instanceof SyntaxError) {
        throw new Error(`Calendar API returned invalid JSON (${response.status}). Check the PSU endpoint logs.`);
      }
      throw failure;
    }
    if (!response.ok) throw new Error(body.error || `Request failed (${response.status}).`);
    return body;
  }, [apiBase]);

  const refresh = useCallback(async () => {
    const current = ++generation.current;
    try {
      const data = await request('/calendars');
      const groups = await Promise.all(data.calendars.map(async calendar => {
        const items = await request(`/calendars/${encodeURIComponent(calendar.id)}/events`);
        return items.map(event => ({ ...event, calendarId: calendar.id, editable: calendar.canEdit && event.editable !== false }));
      }));
      if (generation.current !== current) return;
      setCalendars(data.calendars);
      setCanCreate(data.canCreate);
      setEvents(groups.flat());
      setHidden(previous => previous.filter(calendarId =>
        data.calendars.some(calendar => calendar.id === calendarId)));
      setError('');
    } catch (failure) {
      if (generation.current !== current) return;
      setEvents([]);
      setCalendars([]);
      setError(failure.message);
    } finally {
      if (generation.current === current) setLoading(false);
    }
  }, [request]);

  useEffect(() => {
    refresh();
    return () => { generation.current += 1; };
  }, [refresh]);

  const editableCalendars = calendars.filter(calendar => calendar.canEdit);
  const displayedEvents = useMemo(() => [
    ...events,
    ...readOnlyEvents.map(event => ({ ...event, editable: false, draggable: false, resizable: false }))
  ], [events, readOnlyEvents]);
  const defaultCalendarId = editableCalendars[0]?.id || '';
  const schedulerCalendars = useMemo(() => [...calendars]
    .sort((a, b) => Number(b.id === defaultCalendarId) - Number(a.id === defaultCalendarId))
    .map(calendar => ({
      id: calendar.id, label: calendar.name, color: calendar.color,
      active: !hidden.includes(calendar.id)
    })), [calendars, defaultCalendarId, hidden]);
  const manageableCalendars = calendars.filter(calendar => calendar.canManage);
  const selected = manageableCalendars.find(calendar => calendar.id === selectedCalendar)
    || manageableCalendars[0];
  const eventChange = (method, event) => {
    const operation = eventWrites.current.then(async () => {
      const { calendarId, ...body } = event;
      const suffix = method === 'POST' ? '' : `/${encodeURIComponent(event.id)}`;
      try {
        let payload = body;
        if (method === 'PATCH') {
          const previous = events.find(item => item.id === event.id && item.calendarId === calendarId);
          if (!previous) throw new Error('Event changed. Reload and retry.');
          payload = eventPatch(previous, event);
        }
        await request(`/calendars/${encodeURIComponent(calendarId)}/events${suffix}`, {
          method, ...(method === 'DELETE' ? {} : { body: JSON.stringify(payload) })
        });
      } catch (failure) {
        await refresh();
        setError(failure.message);
        return;
      }
      await refresh();
    });
    eventWrites.current = operation.catch(failure => {
      console.error('Calendar event operation failed:', failure);
      setError(failure.message);
    });
    return operation;
  };
  const saveCalendar = async (event) => {
    event.preventDefault();
    const values = new FormData(event.currentTarget);
    const body = { ...form, name: values.get('name'), color: values.get('color') };
    if (!body.name.trim()) {
      setError('Enter a calendar name on the General tab.');
      return;
    }
    grantFields.forEach(([field]) => {
      body[field] = values.get(field).split(/\r?\n/).map(value => value.trim()).filter(Boolean);
    });
    const existing = !!form.id;
    try {
      await request(`/calendars${existing ? `/${encodeURIComponent(form.id)}` : ''}`, {
        method: existing ? 'PUT' : 'POST', body: JSON.stringify(body)
      });
      setForm(null);
      await refresh();
    } catch (failure) { setError(failure.message); }
  };
  const confirmDeleteCalendar = () => {
    setDeleteTarget({ id: form.id, name: form.name });
  };

  return (
    <div ref={containerRef} className="ud-managed-calendar">
      {!readOnly && <div className="ud-calendar-toolbar">
        <div className="ud-calendar-toolbar-actions">
          <Suspense fallback={<span>Loading calendar settings...</span>}>
            <IconButton key={`${id}-open-settings-${loading}`} id={`${id}-open-settings`}
              aria={{ 'aria-label': 'Calendar settings', title: 'Calendar settings' }}
              icon={{ type: 'icon', icon: 'fa-solid fa-gear', size: 'sm' }}
              disabled={loading}
              onClick={() => {
                setSelectedCalendar(defaultCalendarId);
                setSettings(true);
              }} />
          </Suspense>
        </div>
      </div>}
      {error && <p className="ud-calendar-error" role="alert">{error}</p>}
      {loading ? <p>Loading calendars...</p> :
        <CalendarKitCalendar id={id} initialEvents={displayedEvents} defaultView={defaultView}
          weekStartsOn={weekStartsOn} locale={locale} activeCalendarId={defaultCalendarId} canCreateEvent={!!defaultCalendarId}
          editableCalendars={editableCalendars}
          calendars={schedulerCalendars}
          onCalendarToggle={(calendarId, visible) => setHidden(previous => visible
            ? previous.filter(item => item !== calendarId)
            : [...new Set([...previous, calendarId])])}
          readOnly={readOnly} height={height} theme={theme} layout={layout} language={language}
          onEventAdd={event => eventChange('POST', event)}
          onEventUpdate={event => eventChange('PATCH', event)}
          onEventDelete={event => eventChange('DELETE', event)} />}
      {!readOnly && settings && (
        <Dialog id={`${id}-settings`} title={form ? (form.id ? 'Manage calendar' : 'New calendar') : 'Calendar settings'}
          themeSourceRef={containerRef}
          className={form ? 'ud-calendar-settings-shell' : 'ud-calendar-settings-picker-shell'}
          onClose={() => { setSettings(false); setForm(null); }}>
          <div className="ud-calendar-settings-body">
            {error && <p className="ud-calendar-error" role="alert">{error}</p>}
            {!form ? <>
              {selected ? <div className="ud-calendar-settings-selector">
                <Suspense fallback={<span>Loading calendar selector...</span>}>
                  <Select id={`${id}-manage-calendar`} label="Calendar"
                    options={manageableCalendars.map(calendar => ({ name: calendar.name, value: calendar.id }))}
                    value={selected.id} defaultValue="" onChange={setSelectedCalendar}
                    __version={JSON.stringify([selected.id, manageableCalendars.map(calendar => [calendar.id, calendar.name])])} />
                </Suspense>
                <DialogButton id={`${id}-manage-selected`} primary
                  onClick={() => setForm(calendarForm(selected))}>Manage Selected</DialogButton>
              </div> : <p>You cannot manage any calendars.</p>}
            </> : <form id={`${id}-settings-form`} onSubmit={saveCalendar}>
              <Suspense fallback={<span>Loading calendar fields...</span>}>
              <Tabs key={form.id || 'new'} id={`${id}-settings-tabs`} selectedTabIndex={0}
                variant="fullWidth" orientation="horizontal" scrollButtons={false}
                __version={JSON.stringify(form)}
                tabs={[{
                  id: `${id}-general-tab`, label: 'General', sx: { minWidth: 0, px: 1 },
                  content: <div className="ud-calendar-settings-panel">
              <div className="ud-calendar-details">
                <Textbox id={`${id}-calendar-name`} name="name" label="Name" value={form.name}
                  placeholder="e.g. Team meetings"
                  variant="outlined" size="small" fullWidth valid maxLength={100}
                  __version={JSON.stringify([form.id, form.name])}
                  onChange={name => setForm(previous => previous && previous.id === form.id ? { ...previous, name } : previous)} />
                <Textbox id={`${id}-calendar-color`} name="color" label="Color" value={form.color}
                  textType="color" variant="outlined" size="small" fullWidth valid shrink
                  __version={JSON.stringify([form.id, form.color])}
                  onChange={color => setForm(previous => previous && previous.id === form.id ? { ...previous, color } : previous)} />
              </div>
                  </div>
                }, ...['View', 'Edit', 'Manage'].map(permission => ({
                  id: `${id}-${permission.toLowerCase()}-tab`, label: permission, sx: { minWidth: 0, px: 1 },
                  content: <div className="ud-calendar-settings-panel">
                    <Typography id={`${id}-${permission}-help`} variant="body2"
                      text={permission === 'View' ? 'Read events without changing them.'
                        : permission === 'Edit' ? 'Create, change, and delete events. Includes view.'
                          : 'Change calendar settings and permissions. Includes edit and view.'}
                      sx={{ mb: 2 }} />
                    {permission !== 'Manage' && <Checkbox id={`${id}-all-${permission}`}
                      label={`All signed-in users can ${permission.toLowerCase()}`}
                      checked={form[`AllAuthenticated${permission}`]}
                      __version={JSON.stringify([form.id, form[`AllAuthenticated${permission}`]])}
                      onChange={checked => setForm(previous => previous && ({ ...previous, [`AllAuthenticated${permission}`]: checked }))} />}
                  <div className="ud-calendar-grant-fields">
                    {grantFields.filter(([field]) => field.startsWith(permission)).map(([field, label]) => (
                      <Textbox key={`${form.id || 'new'}-${field}`} id={`${id}-${field}`} name={field} label={label}
                        variant="outlined" size="small" fullWidth valid multiline rows={2}
                        placeholder={field.endsWith('Users') ? 'One username per line\ne.g. alex'
                          : `One PSU role per line\ne.g. Calendar${permission === 'View' ? 'Readers' : permission === 'Edit' ? 'Editors' : 'Managers'}`}
                        value={form[field]} __version={JSON.stringify([form.id, form[field]])}
                        onChange={value => setForm(previous => previous && previous.id === form.id ? { ...previous, [field]: value } : previous)} />
                    ))}
                  </div>
                </div>
                }))]} />
              </Suspense>
            </form>}
          </div>
          <Suspense fallback={null}><Divider id={`${id}-settings-divider`} sx={{ mt: 2 }} /></Suspense>
          <div className="ud-calendar-actions ud-calendar-settings-actions">
            {!form ? <>
              {canCreate && <DialogButton id={`${id}-new-calendar`} onClick={() => setForm(calendarForm(blankCalendar()))}>New calendar</DialogButton>}
              <DialogButton id={`${id}-settings-close`} onClick={() => setSettings(false)}>Close</DialogButton>
            </> : <>
                {form.id && form.id !== 'default' && <DialogButton id={`${id}-calendar-delete`} onClick={confirmDeleteCalendar}>Delete</DialogButton>}
                <DialogButton id={`${id}-calendar-cancel`} onClick={() => setForm(null)}>Cancel</DialogButton>
                <DialogButton id={`${id}-calendar-save`} primary onClick={() => document.getElementById(`${id}-settings-form`).requestSubmit()}>Save</DialogButton>
            </>}
          </div>
        </Dialog>
      )}
      {deleteTarget && <DeleteCalendarConfirmation id={id} name={deleteTarget.name} themeSourceRef={containerRef}
        onClose={() => setDeleteTarget(null)} onDelete={async () => {
          const calendarId = deleteTarget.id;
          await request(`/calendars/${encodeURIComponent(calendarId)}`, { method: 'DELETE' });
          setError('');
          setForm(null);
          setSelectedCalendar(previous => previous === calendarId ? '' : previous);
          setHidden(previous => previous.filter(id => id !== calendarId));
          setCalendars(previous => previous.filter(calendar => calendar.id !== calendarId));
          setEvents(previous => previous.filter(event => event.calendarId !== calendarId));
          await refresh();
          setDeleteTarget(null);
        }} />}
    </div>
  );
};

export default withComponentFeatures(ManagedCalendar);
