// --
// Edits have been made by the LLM since the last human review:
//   - focus current server-proxy iframe

import {
  JupyterFrontEnd,
  JupyterFrontEndPlugin
} from '@jupyterlab/application';
import type { MainAreaWidget } from '@jupyterlab/apputils';
import { PageConfig, URLExt } from '@jupyterlab/coreutils';
import { ILauncher } from '@jupyterlab/launcher';
import type { ITerminal } from '@jupyterlab/terminal';
import { ITranslator } from '@jupyterlab/translation';
import { LabIcon, terminalIcon } from '@jupyterlab/ui-components';

const COMMAND_ID = 'claude-launcher:terminal';
const TAB_COMMAND_ID = 'claude-launcher:tab';
const WINDOW_COMMAND_ID = 'claude-launcher:window';
const PYTHON = 'Python';
const AGENT = 'Agent';
const OTHER = 'Other';

// Original CC0-1.0 terminal/spark icon; no vendor artwork is used.
const CLAUDE_ICON_SVG = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="12" fill="#1f2937"/>
  <path d="M14 18l14 14-14 14" fill="none" stroke="#f9fafb" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
  <rect x="34" y="39" width="18" height="6" rx="3" fill="#f9fafb"/>
  <path d="M50 12l2.2 5.8L58 20l-5.8 2.2L50 28l-2.2-5.8L42 20l5.8-2.2z" fill="#f59e0b"/>
</svg>`;
const claudeIcon = new LabIcon({
  name: 'claude-launcher:icon',
  svgstr: CLAUDE_ICON_SVG
});

const CLAUDE_TERMINAL_THEME = {
  foreground: '#ffffff',
  background: '#000000',
  cursor: '#ffffff',
  cursorAccent: '#000000',
  selectionBackground: '#264f78',
  selectionInactiveBackground: '#3a3a3a',
  black: '#000000',
  red: '#ff5555',
  green: '#50fa7b',
  yellow: '#f1fa8c',
  blue: '#8be9fd',
  magenta: '#ff79c6',
  cyan: '#8be9fd',
  white: '#f8f8f2',
  brightBlack: '#6272a4',
  brightRed: '#ff6e6e',
  brightGreen: '#69ff94',
  brightYellow: '#ffffa5',
  brightBlue: '#d6acff',
  brightMagenta: '#ff92df',
  brightCyan: '#a4ffff',
  brightWhite: '#ffffff'
};
const CLAUDE_THEME_QUERY = `theme=${encodeURIComponent(
  JSON.stringify(CLAUDE_TERMINAL_THEME)
)}`;

const plugin: JupyterFrontEndPlugin<void> = {
  id: 'claude-launcher:plugin',
  description: 'Groups launcher entries and configures Claude terminal behavior.',
  autoStart: true,
  requires: [ILauncher, ITranslator],
  activate: (
    app: JupyterFrontEnd,
    launcher: ILauncher,
    translator: ITranslator
  ) => {
    // Notebook 7 uses the server-proxy New-menu entry instead of the
    // JupyterLab launcher and terminal extension.
    if (PageConfig.getOption('notebookPage')) {
      return;
    }

    const trans = translator.load('jupyterlab');
    const notebookCategory = trans.__('Notebook');
    const consoleCategory = trans.__('Console');

    const categoryFor = (category?: string): string => {
      if (
        category === PYTHON ||
        category === notebookCategory ||
        category === consoleCategory
      ) {
        return PYTHON;
      }
      if (category === AGENT) {
        return AGENT;
      }
      return OTHER;
    };

    const rankFor = (category: string): number => {
      if (category === PYTHON) {
        return 0;
      }
      if (category === AGENT) {
        return 50;
      }
      return 100;
    };

    const remap = (item: any): void => {
      item.category = categoryFor(item.category);
      item.categoryRank = rankFor(item.category);
    };

    // The launcher token is backed by LauncherModel, which exposes items()
    // and stateChanged; the public ILauncher type only declares add().
    const model = launcher as any;

    if (typeof model.items === 'function') {
      const originalAdd = model.add.bind(model);
      model.add = (options: any) => {
        const mapped = { ...options };
        remap(mapped);
        return originalAdd(mapped);
      };

      const layout = (): void => {
        let changed = false;
        for (const item of model.items()) {
          const category = categoryFor(item.category);
          const rank = rankFor(category);
          if (item.category !== category || item.categoryRank !== rank) {
            item.category = category;
            item.categoryRank = rank;
            changed = true;
          }
        }
        if (changed) {
          model.stateChanged.emit(void 0);
        }
      };

      layout();
      void app.restored.then(() => layout());
      setTimeout(layout, 1000);
    }

    app.commands.addCommand(COMMAND_ID, {
      label: 'Claude Code (Terminal Fallback)',
      caption: 'Open a JupyterLab terminal and run Claude Code',
      icon: terminalIcon,
      execute: async () => {
        try {
          const widget = (await app.commands.execute(
            'terminal:create-new'
          )) as MainAreaWidget<ITerminal.ITerminal> | undefined;
          if (!widget) {
            return;
          }
          const session = widget.content.session as any;
          const run = () =>
            session.send({ type: 'stdin', content: ['exec claude\r'] });
          if (session.connectionStatus === 'connected') {
            run();
          } else {
            const onStatus = () => {
              if (session.connectionStatus === 'connected') {
                session.connectionStatusChanged.disconnect(onStatus);
                run();
              }
            };
            session.connectionStatusChanged.connect(onStatus);
          }
        } catch (error) {
          console.error('Could not open the Claude Code terminal:', error);
        }
      }
    });

    const focusServerProxy = (widget: any): void => {
      const iframe = widget?.content?.node;
      if (!(iframe instanceof HTMLIFrameElement)) {
        return;
      }
      if (!String(widget.content.id).startsWith('server-proxy:')) {
        return;
      }
      iframe.focus();
      const win = iframe.contentWindow;
      if (!win) {
        return;
      }
      win.focus();
      try {
        win.document
          .querySelector<HTMLElement>('.xterm-helper-textarea')
          ?.focus();
      } catch {
        // The iframe may not have loaded its document yet.
      }
    };

    const focusCurrentServerProxy = (): void => {
      const widget = (app.shell as any).currentWidget;
      if (widget) {
        setTimeout(() => focusServerProxy(widget), 0);
      }
    };

    const shell = app.shell as any;
    shell.currentChanged?.connect(focusCurrentServerProxy);

    const openServer = async (
      name: string,
      title: string,
      newBrowserTab: boolean
    ): Promise<void> => {
      const widget = await app.commands.execute('server-proxy:open', {
        url: `${URLExt.join(
          PageConfig.getBaseUrl(),
          `${name}/`
        )}?${CLAUDE_THEME_QUERY}`,
        title,
        newBrowserTab,
        id: `server-proxy:${name}`
      });
      if (widget) {
        setTimeout(() => focusServerProxy(widget), 0);
      }
    };

    app.commands.addCommand(TAB_COMMAND_ID, {
      label: 'Claude Code (JupyterLab Tab)',
      caption: 'Open Claude Code in a JupyterLab tab',
      icon: claudeIcon,
      execute: () =>
        openServer('claude', 'Claude Code (JupyterLab Tab)', false)
    });
    app.commands.addCommand(WINDOW_COMMAND_ID, {
      label: 'Claude Code (New Window)',
      caption: 'Open Claude Code in a new browser window',
      icon: claudeIcon,
      execute: () =>
        openServer('claude-window', 'Claude Code (New Window)', true)
    });
    launcher.add({ command: TAB_COMMAND_ID, category: AGENT, rank: 1 });
    launcher.add({ command: WINDOW_COMMAND_ID, category: AGENT, rank: 2 });

    // Collapse the right sidebar after the application restores.
    const collapseRight = (): void => {
      const shell = app.shell as any;
      if (typeof shell.collapseRight === 'function') {
        shell.collapseRight();
      }
    };
    void app.restored.then(() => {
      setTimeout(collapseRight, 250);
      setTimeout(collapseRight, 1500);
    });
  }
};

export default plugin;
