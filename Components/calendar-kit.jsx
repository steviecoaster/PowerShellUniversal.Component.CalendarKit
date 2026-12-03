import React, { Suspense, useEffect, useMemo, useRef, useState } from 'react';
import { Scheduler } from 'calendarkit-pro';
import { expandRecurrences, expansionRange } from 'calendarkit-pro/core';
import { enUS, fr } from 'date-fns/locale';
import { withComponentFeatures } from 'universal-dashboard';
import { Dialog, DialogButton, getComponent } from './psu-dialog';

const Typography = getComponent('mu-typography');

const appThemeStyles = ({ palette, typography }) => ({
  display: 'none',
  // PSU's registered MUI component shares the app's ThemeProvider.
  '& ~ .ck-psu-scheduler .ck-root': {
    '--ck-background': palette.background.default,
    '--ck-foreground': palette.text.primary,
    '--ck-muted': `color-mix(in srgb, ${palette.text.primary} 5%, ${palette.background.default})`,
    '--ck-accent': `color-mix(in srgb, ${palette.primary.main} 12%, ${palette.background.default})`,
    '--ck-muted-foreground': palette.text.secondary,
    '--ck-border': palette.divider,
    '--ck-primary': palette.primary.main,
    '--ck-primary-foreground': palette.primary.contrastText,
    '--ck-ring': palette.primary.main,
    '--ck-destructive': palette.error.main,
    '--ck-destructive-foreground': palette.error.contrastText,
    '--ck-warning': palette.warning.main,
    '--ck-event': palette.primary.main,
    '--ck-event-ink-light': palette.primary.main,
    '--ck-event-ink-dark': palette.primary.light,
    '--ck-font': typography.fontFamily,
    '--ck-font-display': typography.fontFamily
  }
});

const pad = (value) => String(value).padStart(2, '0');
const emptyEvents = [];
let eventSequence = 0;
const newEventId = () => `ck-${Date.now()}-${++eventSequence}-${Math.random().toString(36).slice(2, 10)}`;

const hostColorMode = (element) => {
  const theme = (element?.closest('[data-theme]') || document.documentElement)
    .getAttribute('data-theme')?.toLowerCase();
  return theme === 'dark' || theme === 'light' ? theme : undefined;
};

const useHostColorMode = (calendarRef) => {
  const [mode, setMode] = useState(() => hostColorMode());
  useEffect(() => {
    const update = () => setMode(hostColorMode(calendarRef.current));
    update();
    const observer = new MutationObserver(update);
    observer.observe(document.documentElement, {
      attributes: true, attributeFilter: ['data-theme'], subtree: true
    });
    return () => observer.disconnect();
  }, [calendarRef]);
  return mode;
};

const parseDate = (value) => {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value === 'string') {
    const dateOnly = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
    if (dateOnly) {
      return new Date(Number(dateOnly[1]), Number(dateOnly[2]) - 1, Number(dateOnly[3]));
    }
  }
  return new Date(value);
};

export const serializeEvent = (event) => {
  const start = parseDate(event.start);
  const end = parseDate(event.end);
  const serializeDate = (date) => {
    if (!date || Number.isNaN(date.getTime())) return null;
    return event.allDay
      ? `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
      : date.toISOString();
  };
  return {
    ...event,
    id: event.id == null ? null : String(event.id),
    title: event.title || '',
    start: serializeDate(start),
    end: serializeDate(end),
    allDay: !!event.allDay,
    extendedProps: event.extendedProps || {}
  };
};

const normalizeEvents = (events) => events.filter(Boolean).map(event => {
  const start = parseDate(event.start);
  const end = parseDate(event.end);
  if (!start || Number.isNaN(start.getTime()) || (end && Number.isNaN(end.getTime()))) {
    throw new Error(`Event "${event.title || event.id || '(untitled)'}" has an invalid date.`);
  }
  const defaultEnd = new Date(start);
  if (event.allDay) defaultEnd.setDate(defaultEnd.getDate() + 1);
  else defaultEnd.setTime(defaultEnd.getTime() + 3600000);
  const resolvedEnd = end || defaultEnd;
  if (resolvedEnd <= start) throw new Error(`Event "${event.title || event.id || '(untitled)'}" must end after it starts.`);
  let recurrence = event.recurrence;
  if (recurrence) {
    if (typeof recurrence !== 'object' ||
        (recurrence.exdates != null && !Array.isArray(recurrence.exdates))) {
      throw new Error(`Event "${event.title || event.id || '(untitled)'}" has invalid recurrence details.`);
    }
    const until = recurrence.until ? parseDate(recurrence.until) : undefined;
    const exdates = recurrence.exdates && recurrence.exdates.map(parseDate);
    if ((until && Number.isNaN(until.getTime())) ||
        (exdates && exdates.some(date => !date || Number.isNaN(date.getTime())))) {
      throw new Error(`Event "${event.title || event.id || '(untitled)'}" has an invalid recurrence date.`);
    }
    recurrence = {
      ...recurrence,
      ...(until ? { until } : {}),
      ...(exdates ? { exdates } : {})
    };
  }
  return {
    ...event,
    id: event.id == null || event.id === '' ? newEventId() : String(event.id),
    start,
    end: resolvedEnd,
    draggable: event.editable === false ? false : event.draggable,
    resizable: event.editable === false ? false : event.resizable,
    ...(recurrence ? { recurrence } : {})
  };
});

const notifyHandler = (handler, payload, setError) => {
  if (typeof handler !== 'function') return;
  setError('');
  Promise.resolve().then(() => handler(payload)).then(result => {
    if (result && result.error) {
      throw new Error(result.error.message || String(result.error));
    }
  }).catch(error => {
    console.error('CalendarKit event handler failed:', error);
    setError(`The event handler failed: ${error.message || String(error)}. The change may not have been saved.`);
  });
};

export const CalendarKitCalendar = (props) => {
  props = props || {};
  const {
    id, initialEvents = emptyEvents, defaultView = 'week', readOnly = false, height = 720,
    theme = 'app', layout = 'classic', language, locale = 'en-US', weekStartsOn = 0,
    onEventAdd, onEventUpdate, onEventDelete,
    activeCalendarId, editableCalendars, calendars, onCalendarToggle, canCreateEvent = true
  } = props;
  const [error, setError] = useState('');
  const [calendarEvents, setCalendarEvents] = useState([]);
  const [view, setView] = useState(defaultView);
  const [date, setDate] = useState(() => new Date());
  const [viewOnlyEvent, setViewOnlyEvent] = useState(null);
  const [calendarVisibility, setCalendarVisibility] = useState({});
  const schedulerCalendars = useMemo(() => calendars?.map(calendar => ({
    ...calendar,
    active: onCalendarToggle ? calendar.active : (calendarVisibility[calendar.id] ?? calendar.active)
  })), [calendars, onCalendarToggle, calendarVisibility]);
  const toggleCalendar = onCalendarToggle || ((calendarId, active) => {
    setCalendarVisibility(previous => ({ ...previous, [calendarId]: active }));
  });
  const eventsRef = useRef([]);
  const calendarRef = useRef(null);
  const colorMode = useHostColorMode(calendarRef);
  const dateLocale = useMemo(() => {
    const base = (language || locale).toLowerCase().startsWith('fr') ? fr : enUS;
    return { ...base, options: { ...base.options, weekStartsOn } };
  }, [language, locale, weekStartsOn]);

  useEffect(() => {
    try {
      const nextEvents = normalizeEvents(initialEvents);
      eventsRef.current = nextEvents;
      setCalendarEvents(nextEvents);
      setError('');
    } catch (failure) {
      console.error('CalendarKit event input failed:', failure);
      setError(failure.message);
    }
  }, [initialEvents]);

  useEffect(() => {
    setView(defaultView);
  }, [defaultView]);

  const updateEvents = (update) => {
    const next = update(eventsRef.current);
    eventsRef.current = next;
    setCalendarEvents(next);
  };

  useEffect(() => {
    if (!props.addEvent) return;
    try {
      const added = normalizeEvents([props.addEvent])[0];
      updateEvents(previous => [...previous, added]);
    } catch (failure) {
      console.error('CalendarKit add event failed:', failure);
      setError(failure.message);
    }
  }, [props.addEvent]);

  useEffect(() => {
    if (!Array.isArray(props.setEvents)) return;
    try {
      const nextEvents = normalizeEvents(props.setEvents);
      eventsRef.current = nextEvents;
      setCalendarEvents(nextEvents);
    } catch (failure) {
      console.error('CalendarKit set events failed:', failure);
      setError(failure.message);
    }
  }, [props.setEvents]);

  useEffect(() => {
    if (typeof props.setState === 'function') {
      props.setState({
        events: eventsRef.current,
        currentView: view,
        currentDate: date,
        ...(props.addEvent ? { addEvent: null } : {}),
        ...(Array.isArray(props.setEvents) ? { setEvents: null } : {})
      });
    }
  }, [calendarEvents, view, date, props.addEvent, props.setEvents]);

  const handleCreate = (event) => {
    event = { ...event, id: event.id || newEventId(), calendarId: event.calendarId || activeCalendarId };
    if (event.editable === false || (editableCalendars &&
        !editableCalendars.some(calendar => calendar.id === event.calendarId))) {
      setError('You do not have permission to create this event.');
      return;
    }
    const payload = serializeEvent(event);
    updateEvents(previous => [...previous, event]);
    notifyHandler(onEventAdd, payload, setError);
  };

  const handleUpdate = (event) => {
    const previousEvent = eventsRef.current.find(item => String(item.id) === String(event.id));
    if (!previousEvent || previousEvent.editable === false) {
      setError('You do not have permission to update this event.');
      return;
    }
    if (previousEvent.calendarId && event.calendarId !== previousEvent.calendarId) {
      setError('Moving an event to another calendar is not supported.');
      return;
    }
    updateEvents(previous => previous.map(item =>
      String(item.id) === String(event.id) ? event : item));
    notifyHandler(onEventUpdate, serializeEvent(event), setError);
  };

  const handleDelete = (eventId) => {
    const event = eventsRef.current.find(item => String(item.id) === String(eventId));
    if (!event || event.editable === false) {
      setError('You do not have permission to delete this event.');
      return;
    }
    updateEvents(previous => previous.filter(item => String(item.id) !== String(eventId)));
    notifyHandler(onEventDelete, serializeEvent(event), setError);
  };

  const handleViewOnlyInteraction = (interaction) => {
    const eventId = interaction.target.closest('[data-ck-event-id]')?.getAttribute('data-ck-event-id');
    if (!eventId) return;
    const event = eventsRef.current.find(item => item.id === eventId) ||
      expandRecurrences(eventsRef.current, expansionRange(date)).find(item => item.id === eventId);
    // The native popup ignores per-event editability and reports deletion before callbacks run.
    if (event?.editable === false) {
      interaction.preventDefault();
      interaction.stopPropagation();
      if (interaction.type === 'click') setViewOnlyEvent(event);
    }
  };
  const french = (language || locale).toLowerCase().startsWith('fr');
  const renderViewOnlyEvent = () => {
    const event = viewOnlyEvent;
    const close = () => setViewOnlyEvent(null);
    return (
      <Dialog id={`${id}-event-details`} title={event.title} onClose={close} themeSourceRef={calendarRef}>
        <p>{french ? 'Cet evenement est en lecture seule.' : 'This event is read-only.'}</p>
        <p>{event.start.toLocaleString(locale, event.allDay
          ? { dateStyle: 'full' } : { dateStyle: 'full', timeStyle: 'short' })}</p>
        {event.description && <p>{event.description}</p>}
        {event.location && <p>{event.location}</p>}
        <div className="ud-calendar-dialog-actions">
          <DialogButton id={`${id}-event-details-close`} onClick={close}>
            {french ? 'Fermer' : 'Close'}
          </DialogButton>
        </div>
      </Dialog>
    );
  };

  return (
    <div ref={calendarRef} id={id} className="ck-psu-calendar">
      {error && <p className="ck-psu-calendar-error" role="alert">{error}</p>}
      {theme === 'app' && <Suspense fallback={null}>
        <Typography id={`${id}-app-theme`} className="ck-psu-app-theme"
          component="span" text="" sx={appThemeStyles} />
      </Suspense>}
      <div className="ck-psu-scheduler" style={{ height: `${height}px` }}
        onClickCapture={handleViewOnlyInteraction} onContextMenuCapture={handleViewOnlyInteraction}>
      {/* The scheduler caches selected events; refresh it when server versions change. */}
      <Scheduler
        key={JSON.stringify(calendarEvents.filter(event => event.version).map(event => [event.id, event.version]))}
        events={calendarEvents}
        view={view}
        date={date}
        onViewChange={setView}
        onDateChange={setDate}
        readOnly={readOnly || !canCreateEvent}
        theme={theme === 'app' ? 'calm' : theme}
        mode={colorMode}
        layout={layout}
        language={language || (locale.toLowerCase().startsWith('fr') ? 'fr' : 'en')}
        locale={dateLocale}
        calendars={schedulerCalendars}
        onCalendarToggle={toggleCalendar}
        onEventCreate={handleCreate}
        onEventUpdate={handleUpdate}
        onEventDelete={handleDelete}
        onOccurrenceDelete={(_event, series) => handleUpdate(series)}
      />
      </div>
      {viewOnlyEvent && renderViewOnlyEvent()}
    </div>
  );
};

export default withComponentFeatures(CalendarKitCalendar);
