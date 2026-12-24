# Yenify

Personal iPhone expense tracker. Data stays on the phone. This repo builds an unsigned IPA with GitHub Actions so it can be sideloaded with SideStore.

## Features

- Bank, card, and cash accounts in JPY, USD, INR, and other currencies
- Opening balances and income
- Expenses with optional currency conversion
- Own-account transfers, including ATM withdrawals into cash
- Transfers to other people, counted as expenses
- Optional transfer and ATM fees, recorded as Fees expenses
- Monthly category budgets in JPY
- Home Screen widget for a quick expense

Receipt scanning is not in this first version.

## Build the IPA

1. Push to `main`, or run the **iOS Unsigned IPA** workflow manually.
2. Open the successful Actions run.
3. Download the `Yenify-unsigned-ipa` artifact.
4. Unzip it if GitHub wraps the IPA, then keep `Yenify.ipa`.

A public GitHub repository gets free macOS Actions minutes. A private repository uses the monthly included credit, and macOS minutes consume that quickly.

## Install with SideStore

Yenify needs a Home Screen widget, so install it as a real SideStore app. Do not put Yenify inside LiveContainer. LiveContainer cannot show guest-app widgets.

1. Install SideStore, or LiveContainer + SideStore, on the iPhone.
2. Keep one free-account slot for Yenify. A free Apple ID allows 3 sideloaded apps, including the store itself.
3. In SideStore, import `Yenify.ipa`.
4. If SideStore asks about extensions, keep the widget extension. Do not remove app extensions.
5. Trust the developer profile in **Settings → General → VPN & Device Management**.
6. Open Yenify once so it can write the widget snapshot.
7. Long-press the Home Screen, add the Yenify widget.

If the widget stays empty after install, refresh or reinstall Yenify in SideStore so the app and widget share the same App Group.

Free Apple ID signatures expire after 7 days. Refresh Yenify in SideStore before it expires.

## Money rules

- Own-account transfers and ATM withdrawals are not spending. Only an optional fee is spending.
- Paying another person is an expense.
- Amounts use 2 decimal places.
- Each account keeps its own currency. Home totals and budgets convert to JPY with the rates in **More → Exchange rates**.
