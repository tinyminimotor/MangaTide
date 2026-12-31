import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { webview } from '@kit.ArkWeb';
import { DEBUG } from 'BuildProfile';

let debugWebEngineInitialized: boolean = false;

export default class EntryAbility extends UIAbility {
  onCreate(_want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    if (DEBUG && !debugWebEngineInitialized) {
      webview.WebviewController.initializeWebEngine();
      debugWebEngineInitialized = true;
    }
  }
  onWindowStageCreate(stage: window.WindowStage): void {
    stage.loadContent('pages/Index', (error) => {
      if (error.code) {
        hilog.error(0x0000, 'MangaShelf', 'Unable to load the homepage, error %{public}d', error.code);
      }
    });
  }
}
