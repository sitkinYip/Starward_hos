import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WidgetKind, widgetFormId } from '../business/WidgetSnapshot';
import { AppEnvironment } from '../platform/AppEnvironment';
import { initialWidgetBinding, WidgetForms } from '../platform/widget/WidgetForms';
import { isWidgetKind, WidgetForm, WidgetStore } from '../platform/widget/WidgetStore';

export default class EntryFormAbility extends FormExtensionAbility {
  private forms: WidgetForms | null = null;

  private provider(): WidgetForms {
    if (this.forms === null) {
      const app = this.context.getApplicationContext();
      AppEnvironment.load(this.context.resourceManager, app.applicationInfo.debug, app.applicationInfo.appProvisionType);
      this.forms = new WidgetForms(new WidgetStore(app.filesDir));
    }
    return this.forms;
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    const id: string = widgetFormId(want.parameters?.[formInfo.FormParam.IDENTITY_KEY]);
    const name: Object | undefined = want.parameters?.[formInfo.FormParam.NAME_KEY];
    const dimension: Object | undefined = want.parameters?.[formInfo.FormParam.DIMENSION_KEY];
    const wide: boolean = dimension === formInfo.FormDimension.Dimension_2_4;
    const kind: WidgetKind = isWidgetKind(name) ? name as WidgetKind : 'journey';
    if (id.length > 0 && isWidgetKind(name) && (wide || dimension === formInfo.FormDimension.Dimension_2_2)) {
      const temporary: boolean = want.parameters?.[formInfo.FormParam.TEMPORARY_KEY] === true;
      this.run((forms: WidgetForms) => forms.add(new WidgetForm(id, kind, wide, temporary)));
    }
    return initialWidgetBinding(kind, wide);
  }

  onCastToNormalForm(formId: string): void {
    this.run((forms: WidgetForms) => forms.change(formId));
  }

  onUpdateForm(formId: string): void {
    this.run((forms: WidgetForms) => forms.refresh(formId));
  }

  onFormEvent(formId: string, message: string): void {
    if (message.length > 96) { return; }
    try {
      const params: Record<string, Object> = JSON.parse(message) as Record<string, Object>;
      if (Object.keys(params).length === 1 && params['widgetEvent'] === 'deadline') { this.onUpdateForm(formId); }
    } catch {
      // Ignore messages outside the renderer's deadline event.
    }
  }

  onSizeChanged(formId: string, newDimension: formInfo.FormDimension, _rect: formInfo.Rect): void {
    if (newDimension === formInfo.FormDimension.Dimension_2_2 || newDimension === formInfo.FormDimension.Dimension_2_4) {
      this.run((forms: WidgetForms) => forms.change(formId, newDimension === formInfo.FormDimension.Dimension_2_4));
    }
  }

  onRemoveForm(formId: string): void {
    this.run((forms: WidgetForms) => forms.remove(formId));
  }

  private run(operation: (forms: WidgetForms) => Promise<void>): void {
    try {
      void operation(this.provider()).catch(() => {
        hilog.warn(0, 'StarwardWidget', 'Form storage operation did not complete');
      });
    } catch {
      hilog.warn(0, 'StarwardWidget', 'Form storage unavailable');
    }
  }
}
