part of 'addTransactionPage.dart';

// The inputs of the transaction page: title, notes, date and account.

class SelectIncludeAmount extends StatelessWidget {
  const SelectIncludeAmount(
      {required this.selectedPaid, required this.onSwitched, super.key});
  final bool selectedPaid;
  final Function(bool) onSwitched;

  @override
  Widget build(BuildContext context) {
    return SettingsContainerSwitch(
      icon: selectedPaid
          ? appStateSettings["outlinedIcons"]
              ? Icons.check_circle_outlined
              : Icons.check_circle_rounded
          : appStateSettings["outlinedIcons"]
              ? Icons.cancel_outlined
              : Icons.cancel_rounded,
      title: "include-amount".tr(),
      enableBorderRadius: true,
      backgroundColor:
          Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.7),
      initialValue: selectedPaid,
      onSwitched: onSwitched,
    );
  }
}

class SelectedWalletButton extends StatelessWidget {
  const SelectedWalletButton({
    Key? key,
    required this.onTap,
    required this.selectedWalletName,
  }) : super(key: key);
  final VoidCallback onTap;
  final String selectedWalletName;
  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      borderRadius: 10,
      child: Padding(
        padding:
            const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            ButtonIcon(
              onTap: onTap,
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.account_balance_wallet_outlined
                  : Icons.account_balance_wallet_rounded,
              size: 41,
            ),
            SizedBox(width: 15),
            Expanded(
              child: TextFont(
                text: selectedWalletName,
                fontWeight: FontWeight.bold,
                fontSize: 26,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DateButton extends StatefulWidget {
  const DateButton({
    Key? key,
    required this.initialSelectedDate,
    required this.initialSelectedTime,
    required this.setSelectedDate,
    required this.setSelectedTime,
    this.internalPadding =
        const EdgeInsetsDirectional.only(start: 20, top: 6, bottom: 6, end: 4),
    this.timeBackgroundColor,
  }) : super(key: key);
  final DateTime initialSelectedDate;
  final TimeOfDay initialSelectedTime;
  final Function(DateTime) setSelectedDate;
  final Function(TimeOfDay) setSelectedTime;
  final EdgeInsetsDirectional internalPadding;
  final Color? timeBackgroundColor;

  @override
  State<DateButton> createState() => _DateButtonState();
}

class _DateButtonState extends State<DateButton> {
  late DateTime selectedDate = widget.initialSelectedDate;
  late TimeOfDay selectedTime = widget.initialSelectedTime;

  @override
  Widget build(BuildContext context) {
    String wordedDate = getWordedDateShortMore(selectedDate,
        includeYear: selectedDate.year != DateTime.now().year);
    String wordedDateShort = getWordedDateShort(selectedDate,
        includeYear: selectedDate.year != DateTime.now().year);

    return Tappable(
      color: Colors.transparent,
      onLongPress: () {
        if (DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day,
              selectedTime.hour,
              selectedTime.minute,
            ) !=
            DateTime(
              DateTime.now().year,
              DateTime.now().month,
              DateTime.now().day,
              DateTime.now().hour,
              DateTime.now().minute,
            )) {
          openSnackbar(
            SnackbarMessage(
              title: "date-reset".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.today_outlined
                  : Icons.today_rounded,
              description: "set-to-current-date-and-time".tr(),
            ),
          );
        }
        widget.setSelectedDate(DateTime.now());
        widget.setSelectedTime(TimeOfDay.now());
        setState(() {
          selectedDate = DateTime.now();
          selectedTime = TimeOfDay.now();
        });
      },
      onTap: () async {
        final DateTime picked =
            (await showCustomDatePicker(context, selectedDate) ?? selectedDate);
        setState(() {
          selectedDate = selectedDate.copyWith(
            year: picked.year,
            month: picked.month,
            day: picked.day,
            hour: selectedTime.hour,
            minute: selectedTime.minute,
          );
        });
        widget.setSelectedDate(selectedDate);
      },
      borderRadius: 10,
      child: Padding(
        padding: widget.internalPadding,
        child: Row(
          children: [
            IgnorePointer(
              child: ButtonIcon(
                onTap: () {},
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.calendar_month_outlined
                    : Icons.calendar_month_rounded,
                size: 41,
              ),
            ),
            SizedBox(width: 15),
            Expanded(
              child: TextFont(
                text: wordedDate,
                fontWeight: FontWeight.bold,
                fontSize: 23,
                minFontSize: 18,
                maxLines: 1,
                autoSizeText: true,
                overflowReplacement: TextFont(
                  text: wordedDateShort,
                  fontWeight: FontWeight.bold,
                  fontSize: 23,
                  minFontSize: 15,
                  maxLines: 1,
                  autoSizeText: true,
                ),
              ),
            ),
            SizedBox(width: 10),
            Tappable(
              color: Colors.transparent,
              onTap: () async {
                TimeOfDay? newTime = await showCustomTimePicker(
                  context,
                  selectedTime,
                );
                if (newTime != null) {
                  setState(() {
                    selectedTime = newTime;
                  });
                }
                widget.setSelectedTime(newTime ?? selectedTime);
              },
              borderRadius: 5,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(4),
                child: TimeDigits(
                  timeOfDay: TimeOfDay(
                    hour: selectedTime.hour,
                    minute: selectedTime.minute,
                  ),
                  backgroundColor: widget.timeBackgroundColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SelectTitle extends StatefulWidget {
  SelectTitle({
    Key? key,
    required this.setSelectedTitle,
    required this.setSelectedNote,
    required this.setSelectedCategory,
    required this.setSelectedSubCategory,
    required this.setSelectedDateTime,
    this.selectedTitle,
    this.selectedDate,
    required this.noteInputController,
    required this.setSelectedNoteController,
    this.next,
    this.disableAskForNote = false,
    this.customTitleInputWidgetBuilder,
  }) : super(key: key);
  final Function(String) setSelectedTitle;
  final Function(String) setSelectedNote;
  final Function(TransactionCategory) setSelectedCategory;
  final Function(TransactionCategory) setSelectedSubCategory;
  final Function(DateTime) setSelectedDateTime;
  final String? selectedTitle;
  final DateTime? selectedDate;
  final TextEditingController noteInputController;
  final dynamic Function(String, {bool setInput}) setSelectedNoteController;
  final VoidCallback? next;
  final bool disableAskForNote;
  final Widget Function(FocusNode enterTitleFocus)?
      customTitleInputWidgetBuilder;

  @override
  _SelectTitleState createState() => _SelectTitleState();
}

class _SelectTitleState extends State<SelectTitle> {
  int selectedIndex = 0;
  String selectedText = "";
  TransactionAssociatedTitleWithCategory? selectedAssociatedTitle;
  DateTime selectedDateTime = DateTime.now();
  bool customDateTimeSelected = false;
  bool get foundFromCategory {
    return selectedAssociatedTitle?.type == TitleType.CategoryName ||
        selectedAssociatedTitle?.type == TitleType.SubCategoryName;
  }

  FocusNode enterTitleFocus = FocusNode();

  @override
  void dispose() {
    enterTitleFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    if (widget.selectedDate != null) {
      selectedDateTime = widget.selectedDate ?? DateTime.now();
      customDateTimeSelected = true;
    }

    super.initState();
  }

  void selectTitle() async {
    if (selectedAssociatedTitle?.category != null) {
      if (selectedAssociatedTitle?.type == TitleType.SubCategoryName ||
          selectedAssociatedTitle?.category.mainCategoryPk != null) {
        if (selectedAssociatedTitle!.category.mainCategoryPk != null) {
          widget.setSelectedCategory(await database.getCategoryInstance(
              selectedAssociatedTitle!.category.mainCategoryPk!));
          widget.setSelectedSubCategory(selectedAssociatedTitle!.category);
        }
      } else {
        widget.setSelectedCategory(selectedAssociatedTitle!.category);
      }

      if (foundFromCategory == false)
        widget.setSelectedTitle(selectedAssociatedTitle?.title.title ?? "");
      else
        widget.setSelectedTitle("");
    }

    popRoute(context);
    if (widget.next != null) {
      widget.next!();
    }
  }

  void resetTitleSearch() {
    setState(() {
      selectedAssociatedTitle = null;
    });
    // Update the size of the bottom sheet
    Future.delayed(Duration(milliseconds: 300), () {
      bottomSheetControllerGlobal.snapToExtent(0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopupFramework(
      title: customDateTimeSelected == true &&
              getPlatform() == PlatformOS.isAndroid &&
              getIsFullScreen(context)
          ? null
          : "enter-title".tr(),
      outsideExtraWidget: customDateTimeSelected
          ? null
          : OutsideExtraWidgetIconButton(
              iconData: appStateSettings["outlinedIcons"]
                  ? Icons.calendar_month_outlined
                  : Icons.calendar_month_rounded,
              onPressed: () async {
                DateTime? dateTimeSelected =
                    await selectDateAndTimeSequence(context, selectedDateTime);
                if (dateTimeSelected != null) {
                  setState(() {
                    customDateTimeSelected = true;
                    selectedDateTime = dateTimeSelected;
                  });
                  widget.setSelectedDateTime(selectedDateTime);
                }
                // Update the size of the bottom sheet
                Future.delayed(Duration(milliseconds: 100), () {
                  bottomSheetControllerGlobal.snapToExtent(0);
                  enterTitleFocus.requestFocus();
                });
              },
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedExpanded(
            expand: customDateTimeSelected,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 13),
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: 300),
                child: DateButton(
                  internalPadding: EdgeInsetsDirectional.zero,
                  key: ValueKey(selectedDateTime.toString()),
                  initialSelectedDate: selectedDateTime,
                  initialSelectedTime: TimeOfDay(
                      hour: selectedDateTime.hour,
                      minute: selectedDateTime.minute),
                  setSelectedDate: (date) {
                    selectedDateTime = date;
                    widget.setSelectedDateTime(selectedDateTime);
                    enterTitleFocus.requestFocus();
                  },
                  setSelectedTime: (time) {
                    selectedDateTime = selectedDateTime.copyWith(
                        hour: time.hour, minute: time.minute);
                    widget.setSelectedDateTime(selectedDateTime);
                    enterTitleFocus.requestFocus();
                  },
                  timeBackgroundColor: (appStateSettings["materialYou"]
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : getColor(context, "canvasContainer")),
                ),
              ),
            ),
          ),
          ...(widget.customTitleInputWidgetBuilder != null
              ? [widget.customTitleInputWidgetBuilder!(enterTitleFocus)]
              : [
                  TextInput(
                    icon: appStateSettings["outlinedIcons"]
                        ? Icons.title_outlined
                        : Icons.title_rounded,
                    initialValue: widget.selectedTitle,
                    autoFocus: true,
                    focusNode: enterTitleFocus,
                    onEditingComplete: selectTitle,
                    onChanged: (text) async {
                      selectedText = text;
                      widget.setSelectedTitle(text.trim());

                      if (text.trim() == "" || text.trim().length < 2) {
                        resetTitleSearch();
                        return;
                      }

                      TransactionAssociatedTitleWithCategory?
                          selectedTitleLocal =
                          (await database.getSimilarAssociatedTitles(
                                  title: text, limit: 1))
                              .firstOrNull;

                      if (selectedTitleLocal != null) {
                        // Update the size of the bottom sheet
                        Future.delayed(Duration(milliseconds: 100), () {
                          bottomSheetControllerGlobal.snapToExtent(0);
                        });
                        setState(() {
                          selectedAssociatedTitle = selectedTitleLocal;
                        });
                      } else {
                        resetTitleSearch();
                      }
                    },
                    labelText: "title-placeholder".tr(),
                    padding: EdgeInsetsDirectional.zero,
                  ),
                  AnimatedSizeSwitcher(
                    sizeDuration: Duration(milliseconds: 400),
                    sizeCurve: Curves.easeInOut,
                    child: selectedAssociatedTitle == null
                        ? Container(
                            key: ValueKey(0),
                          )
                        : Container(
                            key: ValueKey(
                                selectedAssociatedTitle?.category.categoryPk),
                            padding: EdgeInsetsDirectional.only(top: 13),
                            child: Tappable(
                              borderRadius: 15,
                              color: Colors.transparent,
                              onTap: () {
                                selectTitle();
                              },
                              child: Row(
                                children: [
                                  CategoryIcon(
                                    categoryPk: "-1",
                                    size: 40,
                                    category: selectedAssociatedTitle?.category,
                                    margin: EdgeInsetsDirectional.zero,
                                    onTap: () {
                                      selectTitle();
                                    },
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TextFont(
                                          text: selectedAssociatedTitle
                                                  ?.category.name ??
                                              "",
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        !foundFromCategory
                                            ? TextFont(
                                                text: "",
                                                richTextSpan: generateSpans(
                                                  context: context,
                                                  fontSize: 16,
                                                  mainText:
                                                      selectedAssociatedTitle
                                                              ?.title.title ??
                                                          "",
                                                  boldedText:
                                                      selectedAssociatedTitle
                                                          ?.partialTitleString,
                                                ),
                                              )
                                            : Container(),
                                      ],
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                  ),
                  if (widget.disableAskForNote == false &&
                          getIsFullScreen(context) ||
                      appStateSettings["askForTransactionNoteWithTitle"])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: 13),
                      child: Container(
                        child: TransactionNotesTextInput(
                          noteInputController: widget.noteInputController,
                          setNotesInputFocused: (isFocused) {},
                          setSelectedNoteController: (note,
                              {bool setInput = true}) {
                            widget.setSelectedNoteController(note,
                                setInput: setInput);
                          },
                        ),
                      ),
                    ),
                  // AnimatedSwitcher(
                  //   duration: Duration(milliseconds: 300),
                  //   child: CategoryIcon(
                  //     key: ValueKey(selectedCategory?.categoryPk ?? ""),
                  //     margin: EdgeInsetsDirectional.zero,
                  //     categoryPk: selectedCategory?.categoryPk ?? 0,
                  //     size: 55,
                  //     onTap: () {
                  //       openBottomSheet(
                  //         context,
                  //         PopupFramework(
                  //           title: "select-category".tr(),
                  //           child: SelectCategory(
                  //             setSelectedCategory: (TransactionCategory category) {
                  //               widget.setSelectedCategory(category);
                  //               setState(() {
                  //                 selectedCategory = category;
                  //               });
                  //             },
                  //           ),
                  //         ),
                  //       );
                  //     },
                  //   ),
                  // ),
                  SizedBox(height: 15),
                  widget.next != null
                      ? Button(
                          label: "select-category".tr(),
                          onTap: () {
                            popRoute(context);
                            if (widget.next != null) {
                              widget.next!();
                            }
                          },
                        )
                      : SizedBox.shrink(),
                ])
        ],
      ),
    );
  }
}

// class SelectTag extends StatefulWidget {
//   SelectTag({Key? key, this.setSelectedCategory}) : super(key: key);
//   final Function(TransactionCategoryOld)? setSelectedCategory;

//   @override
//   _SelectTagState createState() => _SelectTagState();
// }

// class _SelectTagState extends State<SelectTag> {
//   int selectedIndex = 0;
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsetsDirectional.only(bottom: 8.0),
//       child: Center(
//         child: Wrap(
//           alignment: WrapAlignment.center,
//           spacing: 10,
//           children: listTag()
//               .asMap()
//               .map(
//                 (index, tag) => MapEntry(
//                   index,
//                   TagIcon(
//                     tag: tag,
//                     size: 17,
//                     onTap: () {},
//                   ),
//                 ),
//               )
//               .values
//               .toList(),
//         ),
//       ),
//     );
//   }
// }

class SelectText extends StatefulWidget {
  SelectText({
    Key? key,
    required this.setSelectedText,
    this.selectedText,
    this.labelText = "",
    this.next,
    this.nextWithInput,
    this.placeholder,
    this.icon,
    this.autoFocus = true,
    this.readOnly = false,
    this.textCapitalization = TextCapitalization.none,
    this.requestLateAutoFocus = false,
    this.popContext = true,
    this.popContextWhenSet = false,
    this.inputFormatters,
    this.backgroundColor,
    this.widgetBeside,
    required this.buttonLabel,
    this.maxLength,
    this.enableButton = true,
  }) : super(key: key);
  final Function(String) setSelectedText;
  final String? selectedText;
  final VoidCallback? next;
  final Function(String)? nextWithInput;
  final String labelText;
  final String? placeholder;
  final IconData? icon;
  final bool autoFocus;
  final bool readOnly;
  final TextCapitalization textCapitalization;
  final bool requestLateAutoFocus;
  final bool popContext;
  final bool popContextWhenSet;
  final List<TextInputFormatter>? inputFormatters;
  final Color? backgroundColor;
  final Widget? widgetBeside;
  final String? buttonLabel;
  final int? maxLength;
  final bool enableButton;

  @override
  _SelectTextState createState() => _SelectTextState();
}

class _SelectTextState extends State<SelectText> {
  String? input = "";
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    input = widget.selectedText;
    _focusNode = new FocusNode();
    if (widget.requestLateAutoFocus)
      Future.delayed(Duration(milliseconds: 250), () {
        _focusNode.requestFocus();
      });
  }

  onEditingComplete() {
    widget.setSelectedText(input ?? "");
    if (widget.popContext) {
      popRoute(context, input);
    }
    if (widget.next != null) {
      widget.next!();
    }
    if (widget.nextWithInput != null) {
      widget.nextWithInput!(input ?? "");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextInput(
                maxLength: widget.maxLength,
                backgroundColor: widget.backgroundColor,
                inputFormatters: widget.inputFormatters,
                focusNode: _focusNode,
                textCapitalization: widget.textCapitalization,
                icon: widget.icon != null
                    ? widget.icon
                    : appStateSettings["outlinedIcons"]
                        ? Icons.title_outlined
                        : Icons.title_rounded,
                initialValue: widget.selectedText,
                autoFocus: widget.autoFocus,
                readOnly: widget.readOnly,
                onEditingComplete: onEditingComplete,
                onChanged: (text) {
                  input = text;
                  widget.setSelectedText(input!);
                  if (widget.popContextWhenSet) {
                    popRoute(context, input);
                  }
                },
                labelText: widget.placeholder ?? widget.labelText,
                padding: EdgeInsetsDirectional.zero,
              ),
            ),
            if (widget.widgetBeside != null) widget.widgetBeside!,
          ],
        ),
        SizedBox(
          height: widget.buttonLabel != null ? 15 : 5,
        ),
        if (widget.buttonLabel != null)
          Button(
            label: widget.buttonLabel ?? "",
            onTap: onEditingComplete,
            disabled: !widget.enableButton,
          ),
      ],
    );
  }
}

class EnterTextButton extends StatefulWidget {
  const EnterTextButton({
    Key? key,
    required this.title,
    required this.placeholder,
    this.defaultValue,
    required this.setSelectedText,
    this.icon,
  }) : super(key: key);

  final String title;
  final String placeholder;
  final String? defaultValue;
  final Function(String) setSelectedText;
  final IconData? icon;

  @override
  State<EnterTextButton> createState() => _EnterTextButtonState();
}

class _EnterTextButtonState extends State<EnterTextButton> {
  late TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    if (widget.defaultValue != null) {
      _textController = new TextEditingController(text: widget.defaultValue);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 19),
      child: Tappable(
        color: getColor(context, "canvasContainer"),
        onTap: () {
          openBottomSheet(
            context,
            popupWithKeyboard: true,
            PopupFramework(
              title: widget.title,
              child: SelectText(
                setSelectedText: (text) {
                  setTextInput(_textController, text);
                  widget.setSelectedText(text);
                },
                labelText: widget.title,
                selectedText: _textController.text,
                placeholder: widget.placeholder,
                buttonLabel: null,
              ),
            ),
          );
        },
        borderRadius: 15,
        child: IgnorePointer(
          child: TextInput(
            padding: EdgeInsetsDirectional.zero,
            readOnly: true,
            labelText: widget.placeholder,
            icon: widget.icon,
            controller: _textController,
          ),
        ),
      ),
    );
  }
}

class TitleInput extends StatefulWidget {
  const TitleInput({
    required this.setSelectedTitle,
    this.titleInputController,
    this.titleInputScrollController,
    required this.setSelectedCategory,
    required this.setSelectedSubCategory,
    this.padding = const EdgeInsetsDirectional.symmetric(horizontal: 22),
    this.alsoSearchCategories = true,
    this.onNewRecommendedTitle,
    this.onRecommendedTitleTapped,
    this.handleOnRecommendedTitleTapped = true,
    this.unfocusWhenRecommendedTapped = true,
    this.onSubmitted,
    this.autoFocus,
    this.showCategoryIconForRecommendedTitles = true,
    this.labelText,
    this.textToSearchFilter,
    this.getTextToExclude,
    this.onDeleteButton,
    this.tryToCompleteSearch = false,
    this.resizePopupWhenChanged = false,
    this.focusNode,
    this.clearWhenUnfocused = false,
    this.maxLines,
    super.key,
  });
  final Function(String title) setSelectedTitle;
  final TextEditingController? titleInputController;
  final ScrollController? titleInputScrollController;
  final Function(TransactionCategory category) setSelectedCategory;
  final Function(TransactionCategory category) setSelectedSubCategory;
  final EdgeInsetsDirectional padding;
  final bool alsoSearchCategories;
  final VoidCallback? onNewRecommendedTitle;
  final Function(TransactionAssociatedTitleWithCategory)?
      onRecommendedTitleTapped;
  final bool handleOnRecommendedTitleTapped;
  final bool unfocusWhenRecommendedTapped;
  final Function(String)? onSubmitted;
  final bool? autoFocus;
  final bool showCategoryIconForRecommendedTitles;
  final String? labelText;
  final String Function(String)? textToSearchFilter;
  final List<String> Function(String)? getTextToExclude;
  final VoidCallback? onDeleteButton;
  final bool tryToCompleteSearch;
  final bool resizePopupWhenChanged;
  final FocusNode? focusNode;
  final bool clearWhenUnfocused;
  final int? maxLines;

  @override
  State<TitleInput> createState() => _TitleInputState();
}

class _TitleInputState extends State<TitleInput> {
  late TextEditingController _titleInputController;

  @override
  void initState() {
    super.initState();
    if (widget.titleInputController == null) {
      _titleInputController = new TextEditingController();
    } else {
      _titleInputController = widget.titleInputController!;
    }
  }

  List<TransactionAssociatedTitleWithCategory> foundAssociatedTitles = [];

  void fixResizingPopup() {
    Future.delayed(Duration(milliseconds: 100), () {
      bottomSheetControllerGlobal.snapToExtent(1,
          duration: Duration(milliseconds: 625));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.padding,
      child: ClipRRect(
        borderRadius: BorderRadiusDirectional.circular(
            getPlatform() == PlatformOS.isIOS ? 8 : 15),
        child: Column(
          children: [
            Focus(
              onFocusChange: (value) {
                if (value == false && widget.clearWhenUnfocused == true)
                  setState(() {
                    foundAssociatedTitles = [];
                  });
              },
              child: TextInput(
                // To allow the user to select and scroll to the dropdown options
                handleOnTapOutside: false,
                maxLines: widget.maxLines,
                focusNode: widget.focusNode,
                scrollController: widget.titleInputScrollController,
                borderRadius: BorderRadius.zero,
                padding: EdgeInsetsDirectional.zero,
                labelText: widget.labelText ?? "title-placeholder".tr(),
                icon: appStateSettings["outlinedIcons"]
                    ? Icons.title_outlined
                    : Icons.title_rounded,
                controller: _titleInputController,
                onChanged: (text) async {
                  widget.setSelectedTitle(text);
                  List<TransactionAssociatedTitleWithCategory>
                      newFoundAssociatedTitles = [];
                  if (text.trim() != "") {
                    newFoundAssociatedTitles =
                        await database.getSimilarAssociatedTitles(
                      title: widget.textToSearchFilter != null
                          ? widget.textToSearchFilter!(text)
                          : text,
                      excludeTitles: widget.getTextToExclude != null
                          ? widget.getTextToExclude!(text)
                          : [],
                      limit: enableDoubleColumn(context) ? 5 : 3,
                      alsoSearchCategories: widget.alsoSearchCategories,
                      tryToCompleteSearch: widget.tryToCompleteSearch,
                    );
                  }

                  if (foundAssociatedTitles.toString() !=
                      newFoundAssociatedTitles.toString()) {
                    if (widget.resizePopupWhenChanged) fixResizingPopup();
                    if (widget.onNewRecommendedTitle != null)
                      widget.onNewRecommendedTitle!();
                  }

                  foundAssociatedTitles = newFoundAssociatedTitles;
                  setState(() {});
                },
                onSubmitted: widget.onSubmitted,
                autoFocus:
                    widget.autoFocus ?? kIsWeb && getIsFullScreen(context),
              ),
            ),
            AnimatedSizeSwitcher(
              child: foundAssociatedTitles.length <= 0
                  ? Container(
                      key: ValueKey(0),
                    )
                  : AnimatedSize(
                      key: ValueKey(1),
                      duration: Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      alignment: AlignmentDirectional.topCenter,
                      child: Column(
                        children: [
                          HorizontalBreak(
                            padding: EdgeInsetsDirectional.zero,
                            color: dynamicPastel(
                              context,
                              Theme.of(context).colorScheme.secondaryContainer,
                              amount: 0.1,
                              inverse: true,
                            ),
                          ),
                          for (TransactionAssociatedTitleWithCategory foundAssociatedTitle
                              in foundAssociatedTitles)
                            Container(
                              color: appStateSettings["materialYou"]
                                  ? Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                  : getColor(context, "canvasContainer"),
                              child: Tappable(
                                borderRadius: 0,
                                color: Colors.transparent,
                                onTap: () async {
                                  if (widget.handleOnRecommendedTitleTapped) {
                                    if (foundAssociatedTitle
                                            .category.mainCategoryPk !=
                                        null) {
                                      widget.setSelectedCategory(
                                          await database.getCategoryInstance(
                                              foundAssociatedTitle
                                                  .category.mainCategoryPk!));
                                      widget.setSelectedSubCategory(
                                          foundAssociatedTitle.category);
                                    } else {
                                      widget.setSelectedCategory(
                                          foundAssociatedTitle.category);
                                    }

                                    if (foundAssociatedTitle.type !=
                                            TitleType.CategoryName &&
                                        foundAssociatedTitle.type !=
                                            TitleType.SubCategoryName) {
                                      widget.setSelectedTitle(
                                          foundAssociatedTitle.title.title);
                                      setTextInput(_titleInputController,
                                          foundAssociatedTitle.title.title);
                                    } else {
                                      widget.setSelectedTitle("");
                                      setTextInput(_titleInputController, "");
                                    }

                                    if (widget.unfocusWhenRecommendedTapped)
                                      FocusScope.of(context).unfocus();
                                  }

                                  setState(() {
                                    foundAssociatedTitles = [];
                                  });

                                  if (widget.onRecommendedTitleTapped != null)
                                    widget.onRecommendedTitleTapped!(
                                        foundAssociatedTitle);
                                  if (widget.resizePopupWhenChanged)
                                    fixResizingPopup();
                                },
                                child: Row(
                                  children: [
                                    if (widget
                                        .showCategoryIconForRecommendedTitles)
                                      IgnorePointer(
                                        child: CategoryIcon(
                                          categoryPk: foundAssociatedTitle
                                              .title.categoryFk,
                                          size: 23,
                                          margin: EdgeInsetsDirectional.zero,
                                          sizePadding: 16,
                                          borderRadius: 0,
                                        ),
                                      ),
                                    SizedBox(width: 13),
                                    Expanded(
                                        child: Padding(
                                      padding: widget
                                              .showCategoryIconForRecommendedTitles
                                          ? EdgeInsetsDirectional.zero
                                          : const EdgeInsetsDirectional.only(
                                              bottom: 12, top: 11, start: 5),
                                      child: TextFont(
                                        text: "",
                                        richTextSpan: generateSpans(
                                          context: context,
                                          fontSize: 16,
                                          mainText:
                                              foundAssociatedTitle.title.title,
                                          boldedText: foundAssociatedTitle
                                              .partialTitleString,
                                        ),
                                      ),
                                    )),
                                    Opacity(
                                      opacity: 0.65,
                                      child: foundAssociatedTitle.type ==
                                                  TitleType.CategoryName ||
                                              foundAssociatedTitle.type ==
                                                  TitleType.SubCategoryName
                                          ? Padding(
                                              padding:
                                                  const EdgeInsetsDirectional
                                                      .symmetric(
                                                      horizontal: 7.5),
                                              child: Icon(
                                                appStateSettings[
                                                        "outlinedIcons"]
                                                    ? Icons.category_outlined
                                                    : Icons.category_rounded,
                                                size: 20,
                                              ),
                                            )
                                          : IconButtonScaled(
                                              iconData: appStateSettings[
                                                      "outlinedIcons"]
                                                  ? Icons.clear_outlined
                                                  : Icons.clear_rounded,
                                              iconSize: 18,
                                              scale: 1.1,
                                              onTap: () async {
                                                if (widget.onDeleteButton !=
                                                    null)
                                                  widget.onDeleteButton!();
                                                if (widget
                                                    .resizePopupWhenChanged)
                                                  fixResizingPopup();

                                                DeletePopupAction? action =
                                                    await deleteAssociatedTitlePopup(
                                                  context,
                                                  title: foundAssociatedTitle
                                                      .title,
                                                  routesToPopAfterDelete:
                                                      RoutesToPopAfterDelete
                                                          .None,
                                                );
                                                if (action ==
                                                    DeletePopupAction.Delete) {
                                                  foundAssociatedTitles.remove(
                                                      foundAssociatedTitle);
                                                  setState(() {});
                                                }
                                              },
                                            ),
                                    ),
                                    SizedBox(width: 5),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class TransactionNotesTextInput extends StatefulWidget {
  const TransactionNotesTextInput({
    required this.noteInputController,
    required this.setNotesInputFocused,
    required this.setSelectedNoteController,
    super.key,
  });
  final TextEditingController noteInputController;
  final Function(bool) setNotesInputFocused;
  final Function(String note, {bool setInput}) setSelectedNoteController;

  @override
  State<TransactionNotesTextInput> createState() =>
      _TransactionNotesTextInputState();
}

class _TransactionNotesTextInputState extends State<TransactionNotesTextInput> {
  bool notesInputFocused = false;

  @override
  void initState() {
    super.initState();
    widget.noteInputController.addListener(_printLatestValue);
  }

  @override
  void dispose() {
    widget.noteInputController.removeListener(_printLatestValue);
    super.dispose();
  }

  void _printLatestValue() {
    // Nothing to do here
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadiusDirectional.circular(
          getPlatform() == PlatformOS.isIOS ? 8 : 15),
      child: Column(
        children: [
          Focus(
            child: TextInput(
              // Allow the user to edit the notes and scroll freely
              // they have a check button to finish editing
              handleOnTapOutside: false,
              borderRadius: BorderRadius.zero,
              padding: EdgeInsetsDirectional.zero,
              labelText: "notes-placeholder".tr(),
              icon: appStateSettings["outlinedIcons"]
                  ? Icons.sticky_note_2_outlined
                  : Icons.sticky_note_2_rounded,
              controller: widget.noteInputController,
              keyboardType: TextInputType.multiline,
              maxLines: null,
              minLines: 3,
              onChanged: (text) async {
                widget.setSelectedNoteController(text, setInput: false);
              },
            ),
            onFocusChange: (hasFocus) {
              if (hasFocus == false && notesInputFocused == true) {
                notesInputFocused = false;
                widget.setNotesInputFocused(false);
              } else if (hasFocus == true && notesInputFocused == false) {
                notesInputFocused = true;
                widget.setNotesInputFocused(true);
              }
            },
          ),
          HorizontalBreak(
            padding: EdgeInsetsDirectional.zero,
            color: appStateSettings["materialYou"]
                ? dynamicPastel(
                    context,
                    Theme.of(context).colorScheme.secondaryContainer,
                    amount: 0.1,
                    inverse: true,
                  )
                : getColor(context, "lightDarkAccent"),
          ),
        ],
      ),
    );
  }
}

class LinkInNotes extends StatelessWidget {
  const LinkInNotes({
    required this.link,
    required this.onTap,
    this.onLongPress,
    this.iconData,
    this.iconDataAfter,
    this.color,
    this.extraWidget,
    super.key,
  });
  final String link;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final IconData? iconData;
  final IconData? iconDataAfter;
  final Color? color;
  final Widget? extraWidget;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: onTap,
      onLongPress: onLongPress,
      color: color ??
          darkenPastel(
            (appStateSettings["materialYou"]
                ? Theme.of(context).colorScheme.secondaryContainer
                : getColor(context, "canvasContainer")),
            amount:
                Theme.of(context).brightness == Brightness.light ? 0.07 : 0.25,
          ),
      child: Padding(
        padding: EdgeInsetsDirectional.only(
            start: 15, end: extraWidget == null ? 15 : 0, top: 10, bottom: 10),
        child: Row(
          children: [
            Icon(
              iconData ??
                  (appStateSettings["outlinedIcons"]
                      ? Icons.link_outlined
                      : Icons.link_rounded),
            ),
            SizedBox(width: 10),
            Expanded(
              child: TextFont(
                text: getDomainNameFromURL(link),
                fontSize: 16,
                maxLines: 1,
              ),
            ),
            if (iconDataAfter != null) Icon(iconDataAfter),
            if (extraWidget != null) extraWidget!,
          ],
        ),
      ),
    );
  }
}

class HorizontalBreakAbove extends StatelessWidget {
  const HorizontalBreakAbove({
    required this.child,
    this.enabled = true,
    this.padding = const EdgeInsetsDirectional.symmetric(vertical: 10),
    super.key,
  });
  final Widget child;
  final bool enabled;
  final EdgeInsetsDirectional padding;

  @override
  Widget build(BuildContext context) {
    if (enabled == false) return child;
    return Column(
      children: [
        // Divider(indent: 10, endIndent: 10),
        HorizontalBreak(padding: padding),
        child,
      ],
    );
  }
}

class HorizontalBreak extends StatelessWidget {
  const HorizontalBreak(
      {this.padding = const EdgeInsetsDirectional.symmetric(vertical: 10),
      this.color,
      super.key});
  final EdgeInsetsDirectional padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: padding,
      height: 2,
      decoration: BoxDecoration(
        color: color ?? getColor(context, "dividerColor"),
        borderRadius: BorderRadiusDirectional.all(Radius.circular(15)),
      ),
    );
  }
}
