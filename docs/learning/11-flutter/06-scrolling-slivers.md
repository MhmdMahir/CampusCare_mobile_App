# Scrolling: ListView, GridView, slivers, PageView, keep-alive

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Layout & constraints](05-layout-constraints.md) · **Mental model:** [Constraints go down, sizes go up](00-how-it-thinks.md#5-constraints-go-down-sizes-go-up)  
**Official docs:** [ListView](https://api.flutter.dev/flutter/widgets/ListView-class.html) · [CustomScrollView](https://api.flutter.dev/flutter/widgets/CustomScrollView-class.html) · [AutomaticKeepAliveClientMixin](https://api.flutter.dev/flutter/widgets/AutomaticKeepAliveClientMixin-mixin.html)

## In one sentence
Scrollable widgets show more content than fits; `ListView` is the common case, slivers let you mix scrolling pieces, and keep-alive stops off-screen pages from being thrown away.

## Why it exists
Lists of reports can be long, forms are taller than the keyboard leaves room for, and a tab bar should remember where each tab was.

## How it works
- `ListView(children: [...])` builds all children up front: fine for short lists. `ListView.builder` builds lazily: better for long ones.
- `physics:` changes scroll behaviour. `AlwaysScrollableScrollPhysics` lets even a short list be pulled (needed for pull-to-refresh). `NeverScrollableScrollPhysics` disables scrolling.
- `shrinkWrap: true` makes a scrollable size itself to its content (costly for long lists).
- A `CustomScrollView` takes **slivers** (scrollable pieces). Normal box widgets go in via `SliverToBoxAdapter`.
- Children scrolled out of view are destroyed and lose state, unless kept alive with `AutomaticKeepAliveClientMixin` (and its `build` must call `super.build`).

## In this codebase
**Pages that keep their state.** `lib/admin/screens/admin_main_page.dart:47-50` and `:102-111`
```dart
      body: PageView(
        controller: _pager,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final page in _pages) _KeepAlive(page)],
      ),
```
```dart
class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
```
The five tabs are pages of a `PageView` (swiping disabled; the bottom bar animates between them). Without `_KeepAlive`, leaving a tab would dispose it, and coming back would reload its data and reset the Review segment.

**A non-scrolling grid inside a column.** `lib/admin/screens/dashboard/dashboard_screen.dart:74-76`
```dart
                    GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
```
Four fixed tiles: `shrinkWrap` makes the grid only as tall as its content; scrolling is off so the tiles stay pinned.

**Slivers to push a button to the bottom.** `lib/shared/screens/profile_screen.dart:48-53` and `:70-72`
```dart
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: DbBuilder(
```
```dart
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
```
`SliverFillRemaining` fills whatever height is left, so "Log out" sits at the bottom on tall screens and scrolls on short ones.

Also used in: `ListView` in 17 files; `reverse: true` for the chat so new messages appear at the bottom (`chat_panel.dart:106-107`).

## Watch out for
- **`ListView(children: [...])` for large data.** Every row is built at once. Recognise it: `for (final x in bigList)` inside `children:`. Consider `ListView.builder`.
- **Keep-alive forgotten `super.build`.** The mixin silently stops working.

## Check yourself
1. **Predict:** Remove `_KeepAlive` and switch from Review (Tasks segment selected) to Dashboard and back. What do you see?
2. **Change it:** Set `physics: const AlwaysScrollableScrollPhysics()` on the dashboard grid. What changes?
3. **Transfer:** A settings page with a header image that collapses as you scroll, then a list. Which widgets?

<details><summary>Answers</summary>

1. Review rebuilds from scratch: a loading spinner, then the Reports segment again (state was lost).
2. The grid becomes its own small scroll area that can be dragged, competing with the list below.
3. `CustomScrollView(slivers: [SliverAppBar(expandedHeight: ..., flexibleSpace: ...), SliverList(...)])`.
</details>
