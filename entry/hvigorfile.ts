import { hvigor, HvigorPlugin } from '@ohos/hvigor';
import { hapTasks, OhosPluginId, OhosHapContext } from '@ohos/hvigor-ohos-plugin';
import { mkdirSync, existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

// Keep debug-only networking out of the release ArkTS module graph.
const networkPolicy: HvigorPlugin = {
  pluginId: 'mangatide.networkPolicy',
  apply(node) {
    hvigor.nodesEvaluated(() => {
      const ctx = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN) as OhosHapContext;
      const mode = ctx.getBuildMode() === 'debug' ? 'debug' : 'release';
      const root = node.getNodeDir().getPath();
      const dir = join(root, 'build', 'generated');
      const generate = () => {
        const dest = join(dir, 'NetworkPolicy.ets');
        const source = readFileSync(join(root, 'network', mode + '.ets'), 'utf8');
        if (!existsSync(dest) || readFileSync(dest, 'utf8') !== source) {
          mkdirSync(dir, { recursive: true });
          writeFileSync(dest, source);
        }
      };
      generate();
      hvigor.taskGraphResolved(() => {
        node.getTaskByName('default@CreateBuildProfile')?.beforeRun(generate);
      });
    });
  }
};

// Keep this workaround local to the project. The application has no media compression enabled.
const skipOptionalImageTranscoder: HvigorPlugin = {
  pluginId: 'mangashelf.skipOptionalImageTranscoder',
  apply(node) {
    if (process.platform !== 'win32' || process.env.MANGASHELF_USE_SDK_IMAGE_TRANSCODER === '1') {
      return;
    }
    hvigor.taskGraphResolved(() => {
      node.getTaskByName('default@CompileResource')?.beforeRun(() => {
        const path = join(node.getNodeDir().getPath(), 'build', 'default', 'intermediates', 'res', 'default', 'resConfig.json');
        if (!existsSync(path)) {
          return;
        }
        const config = JSON.parse(readFileSync(path, 'utf8'));
        if (config.compression) {
          delete config.compression;
          writeFileSync(path, JSON.stringify(config));
          console.log('[MangaShelf] Disabled optional image transcoding for this Windows build.');
        }
      });
    });
  }
};

export default { system: hapTasks, plugins: [networkPolicy, skipOptionalImageTranscoder] };
