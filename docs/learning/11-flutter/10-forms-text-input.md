# Forms and text input: controllers, validation, dropdowns

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [StatefulWidget & setState](02-stateful-setstate.md), [State lifecycle](03-state-lifecycle-mounted.md) · **Mental model:** [UI = f(state)](00-how-it-thinks.md#2-ui--fstate-change-state-then-ask-for-a-rebuild)  
**Official docs:** [Handle changes to a text field](https://docs.flutter.dev/cookbook/forms/text-field-changes)

## In one sentence
A `TextEditingController` holds what's typed in a `TextField`; this app validates on submit by setting a `_showErrors` flag that turns on each field's `errorText`.

## Why it exists
Forms need to read input, show errors, and stop submission when something is missing. Flutter offers `Form`/`TextFormField` validators, or the manual approach used here, which is simpler to follow.

## How it works
- `TextEditingController`: `.text` reads/writes the content. It holds resources, so `dispose()` it.
- `onChanged` / `onSubmitted` callbacks fire on typing / pressing the keyboard action.
- `InputDecoration(errorText: ...)`: non-null shows a red error under the field.
- `DropdownMenu<T>` with `onSelected` for choices; keep the selection in state.
- Pickers (`showDatePicker`) are async dialogs that return the choice (or `null`).

## In this codebase
`lib/shared/screens/login_screen.dart:103-117`
```dart
              TextField(
                controller: _email,
                enabled: !_loading,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: 'Email',
                  hintText: 'name@tarc.edu.my',
                  errorText: _showErrors && _email.text.trim().isEmpty
                      ? 'Enter your email'
                      : null,
                  border: const OutlineInputBorder(),
                ),
              ),
```
- `controller: _email`: the State reads `_email.text` on submit.
- `enabled: !_loading`: locked while signing in.
- `textInputAction` + `autofillHints`: keyboard "Next" key and password-manager autofill (inside the `AutofillGroup` at `:92`).
- `errorText` is computed every build from `_showErrors` + current text, so the error disappears as soon as the user fixes it *and* something triggers a rebuild.

**A read-only field that opens a picker.** `lib/admin/screens/review/create_task_form_screen.dart:108-120` (trimmed) and `:34-46`
```dart
          TextField(
            controller: _dueDateText,
            readOnly: true,
            onTap: _pickDate,
```
```dart
    if (d == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    setState(() => _dueDate = d);
    _dueDateText.text = '${two(d.day)}/${two(d.month)}/${d.year}';
```
The real value is `_dueDate` (a `DateTime`); the controller only holds its display text.

**Dropdown state.** `create_task_form_screen.dart:101`: `onSelected: (p) => setState(() => _priority = p ?? _priority),`

Also used in: `TextEditingController` 10 times in 6 files; the same `_showErrors` pattern in the venue, category, reject and create-account forms.

## Watch out for
- **Error doesn't clear while typing.** `errorText` only re-evaluates on rebuild; typing alone doesn't call `setState` here. Check whether this is the UX you want.
- **Double submit.** The submit buttons stay enabled during the `await`. See [spot-check](../90-spot-check.md#lifecycle).
- **Trim consistency.** `login_screen.dart:36` trims the email for validation, and `signIn` trims again (`supabase_auth_service.dart:43`). Recognise it: validate and send the *same* value.

## Check yourself
1. **Predict:** The user taps "Log in" with only an email. They then type a password. Does the "Enter your password" error disappear as they type?
2. **Change it:** Remove `_dueDateText.dispose()`. What's the effect?
3. **Transfer:** Add a "Phone (optional)" field that must be digits if filled. Where does the check go?

<details><summary>Answers</summary>

1. Not immediately. No `setState` on typing, so the error stays until the next rebuild (e.g. pressing Log in again).
2. A small memory leak each time the form is opened and closed; nothing visible.
3. In `_submit` (set `_showErrors = true` and return if invalid) and in that field's `errorText` expression, e.g. `_showErrors && phone.isNotEmpty && !RegExp(r'^\d+$').hasMatch(phone) ? 'Digits only' : null`.
</details>
