part of 'walletDetailsPage.dart';

// The smaller widgets of the account page.

class DisabledButton extends StatelessWidget {
  const DisabledButton(
      {required this.child, required this.disabled, super.key});
  final Widget child;
  final bool disabled;
  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: disabled,
      child: AnimatedOpacity(
        duration: Duration(milliseconds: 200),
        opacity: disabled ? 0.3 : 1,
        child: child,
      ),
    );
  }
}

class AppBarIconAppear extends StatefulWidget {
  const AppBarIconAppear({
    required this.scrollController,
    required this.child,
    Key? key,
  }) : super(key: key);

  final ScrollController scrollController;
  final Widget child;

  @override
  _AppBarIconAppearState createState() => _AppBarIconAppearState();
}

class _AppBarIconAppearState extends State<AppBarIconAppear> {
  bool animateIn = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    bool tempAnimateIn;
    if (widget.scrollController.offset /
            widget.scrollController.position.maxScrollExtent >=
        0.99)
      tempAnimateIn = true;
    else
      tempAnimateIn = false;

    if (tempAnimateIn != animateIn) {
      setState(() {
        animateIn = tempAnimateIn;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScaleOpacity(
      animateIn: animateIn,
      child: widget.child,
    );
  }
}

class SelectedPeriodAppBar extends StatefulWidget {
  const SelectedPeriodAppBar({
    required this.scrollController,
    required this.forceHide,
    required this.selectPeriodContent,
    required this.animationProgress,
    Key? key,
  }) : super(key: key);

  final ScrollController scrollController;
  final bool forceHide;
  final Widget selectPeriodContent;
  final double animationProgress;

  @override
  _SelectedPeriodAppBarState createState() => _SelectedPeriodAppBarState();
}

class _SelectedPeriodAppBarState extends State<SelectedPeriodAppBar> {
  bool dropdown = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    bool tempDropdown;
    if (widget.scrollController.offset /
            widget.scrollController.position.maxScrollExtent >=
        0.99)
      tempDropdown = true;
    else
      tempDropdown = false;

    if (tempDropdown != dropdown) {
      setState(() {
        dropdown = tempDropdown;
      });
    }
  }

  Size bannerSize = Size(0, 0);

  @override
  Widget build(BuildContext context) {
    double totalTranslation = 56 + MediaQuery.of(context).padding.top;
    return Transform.translate(
      offset: Offset(0, -1),
      child: ClipRRect(
        clipper: TopSideClipper(totalTranslation),
        child: Stack(
          children: [
            AnimatedPositionedDirectional(
              curve: Curves.easeInOutCubicEmphasized,
              duration: Duration(milliseconds: 650),
              top: (dropdown &&
                      widget.animationProgress < 0.5 &&
                      widget.forceHide == false)
                  ? totalTranslation
                  : (-bannerSize.height),
              start: 0,
              end: 0,
              child: WidgetSize(
                onChange: (size) {
                  bannerSize = size;
                },
                child: Container(
                  child: widget.selectPeriodContent,
                  decoration: BoxDecoration(
                    boxShadow: boxShadowCheck(boxShadowSharp(context)),
                    color: dynamicPastel(
                      context,
                      Theme.of(context).colorScheme.secondaryContainer,
                      amountDark: 0.15,
                      amountLight: 0.3,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TopSideClipper extends CustomClipper<RRect> {
  final double customAmount;

  TopSideClipper(this.customAmount);

  @override
  RRect getClip(Size size) {
    final radius = Radius.circular(0);
    final topRect = RRect.fromRectAndRadius(
      Rect.fromPoints(Offset(0, customAmount), Offset(size.width, size.height)),
      radius,
    );
    return topRect;
  }

  @override
  bool shouldReclip(CustomClipper<RRect> oldClipper) {
    return false;
  }
}

class SizeOut extends StatefulWidget {
  const SizeOut({super.key});

  @override
  State<SizeOut> createState() => _SizeOutState();
}

class _SizeOutState extends State<SizeOut> {
  bool expanded = true;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, () {
      setState(() {
        expanded = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: Duration(milliseconds: 700),
      curve: Curves.easeInOutCubicEmphasized,
      child: Container(
        height: expanded ? 1000 : 0,
      ),
    );
  }
}

class SelectedPeriodHeaderLabel extends StatelessWidget {
  const SelectedPeriodHeaderLabel(
      {required this.color,
      required this.textColor,
      required this.text,
      required this.onTap,
      required this.iconData,
      super.key});
  final Color color;
  final Color textColor;
  final String text;
  final VoidCallback onTap;
  final IconData iconData;
  @override
  Widget build(BuildContext context) {
    return Tappable(
      color: color,
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.all(5),
              child: Icon(
                iconData,
                size: 24,
                color: textColor,
              ),
            ),
            SizedBox(
              width: 3,
            ),
            Flexible(
              child: TextFont(
                text: text,
                fontSize: 18.5,
                textColor: textColor,
                fontWeight: FontWeight.bold,
                maxLines: 2,
              ),
            )
          ],
        ),
      ),
      borderRadius: getPlatform() == PlatformOS.isIOS ? 10 : 15,
      onTap: onTap,
    );
  }
}

class AmountSpentEntryRow extends StatelessWidget {
  const AmountSpentEntryRow({
    super.key,
    required this.openPage,
    required this.textColor,
    required this.label,
    required this.totalWithCountStream,
    this.totalWithCountStream2,
    this.hide = false,
    this.forceShow = false,
    this.extraText,
    this.absolute = true,
    this.invertSign = false,
  });
  final Color textColor;
  final String label;
  final Widget openPage;
  final Stream<TotalWithCount?> totalWithCountStream;
  final Stream<TotalWithCount?>? totalWithCountStream2;
  final bool hide;
  final bool forceShow;
  final String? extraText;
  final bool absolute;
  final bool invertSign;

  @override
  Widget build(BuildContext context) {
    return DoubleTotalWithCountStreamBuilder(
      totalWithCountStream: totalWithCountStream,
      totalWithCountStream2: totalWithCountStream2,
      builder: (context, snapshot) {
        double totalSpent = absolute
            ? (snapshot.data?.total ?? 0).abs()
            : (snapshot.data?.total ?? 0) * (invertSign == true ? -1 : 1);
        int totalCount = snapshot.data?.count ?? 0;
        return CustomContextMenu(
          buttonItems: [
            ContextMenuButtonItem(
              type: ContextMenuButtonType.copy,
              onPressed: () {
                ContextMenuController.removeAny();
                copyToClipboard(label +
                    addAmountToString("", totalCount, extraText: extraText) +
                    " • " +
                    convertToMoney(
                      alwaysShow: true,
                      Provider.of<AllWallets>(context, listen: false),
                      totalSpent,
                      finalNumber: totalSpent.abs(),
                    ));
              },
            ),
          ],
          tappableBuilder: (onLongPress) => AnimatedExpanded(
            axis: Axis.vertical,
            expand: forceShow ||
                ((totalCount > 0 || totalSpent != 0) && hide == false),
            child: OpenContainerNavigation(
              borderRadius: 0,
              openPage: openPage,
              closedColor: getColor(context, "lightDarkAccentHeavyLight"),
              button: (openContainer) {
                return Tappable(
                  color: getColor(context, "lightDarkAccentHeavyLight"),
                  borderRadius: 0,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 20, vertical: 6),
                    child: Container(
                      child: Row(
                        mainAxisSize: MainAxisSize.max,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                return Row(
                                  children: [
                                    // Constrained box allows us to achieve a full width expander
                                    // Constrained box allows for text wrapping/cut-off since we set a maxWidth
                                    // We can get a layout that is more dynamic and looks like:
                                    // [-----------------------Full Width-------------------------]
                                    // [---Label----] [-------------------------------------------]
                                    // [--------------------Label--------------------] [----------]
                                    // Compared to
                                    // [-----------------------Full Width-------------------------]
                                    // [---------Expanded---------][--Flexible--]
                                    // Where expanded is limited to 50%
                                    // Can see this issue: https://stackoverflow.com/a/74310309
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                          maxWidth: constraints.maxWidth - 10),
                                      child: TextFont(
                                        text: "",
                                        maxLines: 1,
                                        textAlign: TextAlign.start,
                                        richTextSpan: [
                                          TextSpan(
                                            text: label,
                                            style: TextStyle(
                                              fontSize: 18,
                                              color: getColor(context, "black"),
                                              fontFamily:
                                                  appStateSettings["font"],
                                              fontFamilyFallback: ['Inter'],
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          TextSpan(
                                            text: addAmountToString(
                                                " ", totalCount,
                                                extraText: extraText),
                                            style: TextStyle(
                                              fontSize: 15,
                                              color: getColor(
                                                  context, "textLight"),
                                              fontFamily:
                                                  appStateSettings["font"],
                                              fontFamilyFallback: ['Inter'],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Container(
                                        margin: EdgeInsetsDirectional.only(
                                            start: 10, end: 10, top: 1),
                                        height: 2,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .secondaryContainer
                                            .withOpacity(0.5),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          CountNumber(
                            lazyFirstRender: false,
                            count: totalSpent,
                            duration: Duration(milliseconds: 1000),
                            initialCount: 0,
                            textBuilder: (number) {
                              return TextFont(
                                textAlign: TextAlign.end,
                                text: convertToMoney(
                                  Provider.of<AllWallets>(context),
                                  number,
                                  finalNumber: totalSpent.abs(),
                                ),
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                textColor: textColor,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  onTap: () async {
                    openContainer();
                  },
                  onLongPress: onLongPress,
                );
              },
            ),
          ),
        );
      },
    );
  }
}
