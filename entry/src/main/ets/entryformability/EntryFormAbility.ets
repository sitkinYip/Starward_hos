import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { WidgetKind, widgetFormId } from '../business/WidgetSnapshot';
import { AppEnvironment } from '../platform/AppEnvironment';
import { readWidgetEvent } from '../platform/widget/WidgetEvent';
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
    const allowed = isWidgetKind(name) && (wide || dimension === formInfo.FormDimension.Dimension_2_2 ||
      (kind === 'milestone' && (dimension === formInfo.FormDimension.Dimension_4_4 ||
        dimension === formInfo.FormDimension.DIMENSION_6_4)));
    if (id.length > 0 && allowed) {
      const temporary: boolean = want.parameters?.[formInfo.FormParam.TEMPORARY_KEY] === true;
      const form = new WidgetForm(id, kind, wide, temporary);
      form.dimension = dimension as number;
      this.run((forms: WidgetForms) => forms.add(form));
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
    const event = readWidgetEvent(message);
    if (event === 'deadline') { this.onUpdateForm(formId); }
  }

  onSizeChanged(formId: string, newDimension: formInfo.FormDimension, _rect: formInfo.Rect): void {
    this.run((forms: WidgetForms) => forms.change(formId, newDimension === formInfo.FormDimension.Dimension_2_4, newDimension));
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
