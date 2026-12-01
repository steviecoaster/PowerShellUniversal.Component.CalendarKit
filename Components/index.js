import ManagedCalendar from './managed-calendar';
import CalendarKitCalendar from './calendar-kit';

import './calendar-editor.css';
import './calendar-kit.css';

UniversalDashboard.register("ud-calendar", CalendarKitCalendar);
UniversalDashboard.register("ud-managed-calendar", ManagedCalendar);
UniversalDashboard.register("ud-calendar-kit", CalendarKitCalendar);
UniversalDashboard.register("ud-managed-calendar-kit", ManagedCalendar);
