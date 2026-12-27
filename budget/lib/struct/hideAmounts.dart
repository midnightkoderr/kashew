import 'package:budget/functions.dart';
import 'package:budget/struct/amountPrivacy.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/settingsContainers.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const MethodChannel _privacyChannel = MethodChannel("com.kashew/privacy");

// Keeps the app's content out of the list of recent apps while the app lock is
// on or amounts are hidden. Called at start and when one of the two changes
Future<void> syncHideInRecents() async {
  if (getPlatform(ignoreEmulation: true) != PlatformOS.isAndroid) return;
  try {
    await _privacyChannel.invokeMethod("setHideInRecents", {
      "hide": appStateSettings["requireAuth"] == true ||
          AmountPrivacy.isOn(appStateSettings["hideAmounts"]),
    });
  } catch (e) {
    print("Could not hide the app in the recent apps: " + e.toString());
  }
}

// Amounts are formatted all over the app, also on pages under the current one
void _rebuildEverything() {
  void rebuild(Element element) {
    element.markNeedsBuild();
    element.visitChildren(rebuild);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
}

void setAmountsRevealed(bool revealed) {
  if (AmountPrivacy.revealed == revealed) return;
  AmountPrivacy.revealed = revealed;
  _rebuildEverything();
}

// The eye on the home page: shows the amounts until the app is left
class ShowAmountsButton extends StatelessWidget {
  const ShowAmountsButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (AmountPrivacy.isOn(appStateSettings["hideAmounts"]) == false)
      return SizedBox.shrink();
    bool revealed = AmountPrivacy.revealed;
    return Tooltip(
      message: revealed ? "hide-amounts".tr() : "show-amounts".tr(),
      child: IconButton(
        padding: EdgeInsetsDirectional.all(15),
        onPressed: () => setAmountsRevealed(!revealed),
        icon: Icon(
          revealed
              ? appStateSettings["outlinedIcons"]
                  ? Icons.visibility_outlined
                  : Icons.visibility_rounded
              : appStateSettings["outlinedIcons"]
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_off_rounded,
        ),
      ),
    );
  }
}

class HideAmountsSetting extends StatelessWidget {
  const HideAmountsSetting({super.key});

  @override
  Widget build(BuildContext context) {
    return SettingsContainerDropdown(
      title: "hide-amounts".tr(),
      description: "hide-amounts-description".tr(),
      icon: appStateSettings["outlinedIcons"]
          ? Icons.visibility_off_outlined
          : Icons.visibility_off_rounded,
      initial: AmountPrivacy.styles.contains(appStateSettings["hideAmounts"])
          ? appStateSettings["hideAmounts"]
          : AmountPrivacy.off,
      items: AmountPrivacy.styles,
      onChanged: (value) async {
        AmountPrivacy.revealed = false;
        await updateSettings("hideAmounts", value, updateGlobalState: true);
        _rebuildEverything();
      },
      getLabel: (item) {
        switch (item) {
          case AmountPrivacy.blurred:
            return "blurred".tr();
          case AmountPrivacy.masked:
            return AmountPrivacy.stars;
          default:
            return "off".tr();
        }
      },
    );
  }
}
