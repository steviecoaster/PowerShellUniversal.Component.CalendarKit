import React, { Suspense, useEffect, useLayoutEffect, useRef } from 'react';

export const getComponent = (type) => {
  const component = UniversalDashboard.components.find(item => item.type === type);
  if (!component) throw new Error(`PSU component "${type}" is not available.`);
  return component.component;
};

const Paper = getComponent('mu-paper');
const Button = getComponent('mu-button');
const Typography = getComponent('mu-typography');

export const DialogButton = ({ id, children, onClick, primary = false, disabled = false }) => {
  const action = useRef(onClick);
  action.current = onClick;
  return (
    <Suspense fallback={<button type="button" disabled>{children}</button>}>
      <Button key={id} id={id} text={children} variant={primary ? 'contained' : 'text'}
        __version={JSON.stringify([children, primary, disabled])}
        color="primary" disabled={disabled} onClick={() => Promise.resolve().then(() => action.current())} />
    </Suspense>
  );
};

const calendarThemeTokens = [
  '--ck-background', '--ck-foreground', '--ck-border', '--ck-muted',
  '--ck-muted-foreground', '--ck-primary', '--ck-primary-foreground',
  '--ck-ring', '--ck-destructive'
];

export const Dialog = ({ id, title, onClose, children, className = '', themeSourceRef }) => {
  const content = useRef(null);
  const overlay = useRef(null);
  useLayoutEffect(() => {
    const root = themeSourceRef?.current?.querySelector('.ck-root');
    if (!root || !overlay.current) return;
    const update = () => {
      const styles = getComputedStyle(root);
      calendarThemeTokens.forEach(token => {
        overlay.current.style.setProperty(token, styles.getPropertyValue(token));
      });
      overlay.current.style.fontFamily = styles.fontFamily;
      overlay.current.style.colorScheme = styles.colorScheme;
    };
    update();
    const observer = new MutationObserver(records => {
      if (records.some(record => !overlay.current.contains(record.target))) update();
    });
    observer.observe(root, { attributes: true, attributeFilter: ['data-ck-mode', 'data-ck-theme', 'class', 'style'] });
    for (let ancestor = root.parentElement; ancestor; ancestor = ancestor.parentElement) {
      observer.observe(ancestor, { attributes: true, attributeFilter: ['data-theme', 'class', 'style'] });
    }
    const calendar = root.closest('.ck-psu-calendar');
    if (calendar) {
      observer.observe(calendar, {
        childList: true, characterData: true, subtree: true, attributes: true,
        attributeFilter: ['data-theme', 'class', 'style']
      });
    }
    return () => observer.disconnect();
  }, [themeSourceRef]);
  useEffect(() => {
    const previous = document.activeElement;
    const initial = content.current && content.current.querySelector('[autofocus], input, textarea, select, button');
    if (initial) initial.focus();
    return () => { if (previous && previous.isConnected) previous.focus(); };
  }, []);

  const handleKeyDown = (event) => {
    if (event.key === 'Escape') {
      event.stopPropagation();
      onClose();
      return;
    }
    if (event.key !== 'Tab') return;
    const controls = Array.from(content.current.querySelectorAll('input:not(:disabled), textarea:not(:disabled), select:not(:disabled), button:not(:disabled), [tabindex]:not([tabindex="-1"])'));
    if (!controls.length) { event.preventDefault(); return; }
    const first = controls[0];
    const last = controls[controls.length - 1];
    if (!content.current.contains(document.activeElement)) {
      event.preventDefault();
      (event.shiftKey ? last : first).focus();
      return;
    }
    if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last.focus(); }
    if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first.focus(); }
  };

  return (
    <div ref={overlay} className="ud-calendar-overlay" onKeyDown={handleKeyDown}>
      <div className={`ud-calendar-dialog-shell ${className}`}>
        <Suspense fallback={<div className="ud-calendar-paper-fallback" />}>
          <Paper id={`${id}-paper`} elevation={24} children={[]} className="ud-calendar-paper"
            style={{ margin: 0, padding: 0 }} />
        </Suspense>
        <section ref={content} className="ud-calendar-dialog" role="dialog" aria-modal="true" aria-labelledby={`${id}-title`}>
          <Suspense fallback={<h2 id={`${id}-title`}>{title}</h2>}>
            <Typography id={`${id}-title`} variant="h6" component="h2" text={title}
              __version={title} sx={{ mb: 2, flexShrink: 0 }} />
          </Suspense>
          {children}
        </section>
      </div>
    </div>
  );
};
