import {
  JupyterFrontEnd,
  JupyterFrontEndPlugin
} from '@jupyterlab/application';
import type { MainAreaWidget } from '@jupyterlab/apputils';
import { ILauncher } from '@jupyterlab/launcher';
import type { ITerminal } from '@jupyterlab/terminal';
import { ITranslator } from '@jupyterlab/translation';
import { terminalIcon } from '@jupyterlab/ui-components';

const COMMAND_ID = 'claude-launcher:terminal';
const PYTHON = 'Python';
const AGENT = 'Agent';
const OTHER = 'Other';

const plugin: JupyterFrontEndPlugin<void> = {
  id: 'claude-launcher:plugin',
  description: 'Adds a JupyterLab-terminal Claude launcher and rows.',
  autoStart: true,
  requires: [ILauncher, ITranslator],
  activate: (
    app: JupyterFrontEnd,
    launcher: ILauncher,
    translator: ITranslator
  ) => {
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
      label: 'Claude Code (JupyterLab Terminal)',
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
            session.send({ type: 'stdin', content: ['claude\r'] });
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

    launcher.add({
      command: COMMAND_ID,
      category: AGENT,
      rank: 1
    });
  }
};

export default plugin;
