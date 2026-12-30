# Inventory help

Local help target for the Bifrost Inventory message types. The external documentation site is still owned by the documentation team. This page is the in-repo target for HelpLinks until that site publishes `help/inventory`.

## Set up with the wizard

Open **Assisted Setup → Set up Bifrost Inventory**, or **Inventory Setup → Setup Wizard**. The wizard explains what the app adds, shows whether outbound HTTP is enabled for the app (the **Enable HTTP in Bifrost Setup** action opens Foundation's setup wizard; Inventory never writes the HTTP setting), lists the assignable permission set `BIFROST InvPost ori` and opens Users and Permission Sets, and shows the company's Inventory domains read-only. Choose **Finish** to mark the setup complete; closing early leaves it unchanged.

## Message types

- Inventory.Attribute.Get, Create, Update, and AttributeDefinition.Create
- Inventory.ItemSubstitution.Get
- Inventory.ItemReference.Resolve and Inventory.ItemReference.Set
- Inventory.AvailabilityByPeriod.Get
- Inventory.AgedInventory.Get
- Inventory.ItemCharge.Assign and Inventory.ItemCharge.Get
- Inventory.TransferOrder.Create, Release, Reopen, Post, Ship, Receive, PreviewPost, Statistics
- Inventory.AssemblyOrder.Create, RefreshLines, Release, Reopen, Post, PreviewPost, Statistics
- Inventory.Transfer.UndoShipment
- Inventory.Transfer.UndoReceipt is not an active type. The released identifier stays for compatibility and is excluded from discovery, because this platform has no native undo of a posted transfer receipt. Return the goods with a new transfer order.
- Inventory.Assembly.UndoPost
- Inventory.Tracking.Get, Assign, Delete, TrackingAvailability.Get, and TrackingInfo.Get
- Inventory.ItemTracing.Get
- Inventory.Reservation.Get, Create, Cancel, and AutoReserve
- Inventory.OrderTracking.Get
- Inventory.ItemApplication.Get, Unapply, and Reapply
- Inventory.ItemCategory.Get and Inventory.ItemCategory.Set
- Inventory.Reclassification.Check, PreviewPost, and Post
- Inventory.Period.Get, Close, and Reopen
- Inventory.SKU.Get and Inventory.SKU.Create
- Inventory.Price.Update
- Inventory.Cost.Get, Cost.Update, AdjustCost.Run, CostToGL.Post, and CostToGL.Test
- Inventory.Revaluation.Calculate, PreviewPost, and Post
- Inventory.CycleCount.Calculate (cycle counting journal by counting period; posting stays with Inventory.PhysInventory.Post)
- Inventory.PhysInventory.Calculate, RecordCount, Record, Check, PreviewPost, and Post
- Inventory.PlanningWorksheet.Calculate and Inventory.PlanningWorksheet.CarryOut

The published help is `https://docs.bifrost.origo.is/en-us/inventory/` (product page) and
`https://docs.bifrost.origo.is/{locale}/help/inventory/inventory-setup` (context-sensitive help for
the Inventory Setup page).

Inventory Setup can also be opened from the Bifröst page: **Setup** in the menu bar, Inventory Setup, after Bifrost Setup (Bifrost Foundation 28.0.26 or later). It is also in Related, right after Bifrost Setup.

Icelandic translations are in `app/Translations/Bifrost Inventory.is-IS.xlf`. SourceGuards.yaml is not enabled for HelpLinks, IcelandicXlfInSync, or MixedLanguageLabels in this change. Those jobs stay unwired until the guards pass and infrastructure review approves them.

## Create an assembly order with a description

```json
{"type":"Inventory.AssemblyOrder.Create","data":{"itemNo":"1924-W","quantity":4,"description":"Assembly for the showroom"}}
```

`subject` is not used when an order is created. The other assembly order types take the order number or its SystemId in `subject`, or in `data` as `documentNo` or `systemId`; every identifier that is sent must find the same order.

`Inventory.AssemblyOrder.RefreshLines` rebuilds only the component lines of an Open assembly order from the current BOM of the parent item. Manual changes to component lines are replaced. The order header stays as it is, including the description, quantity, quantity to assemble, variant, unit of measure, location, bin, dates and dimensions. An order that is Released or linked to a sales line, or whose parent item is blocked, is refused. For a Released order the answer is `PreconditionFailed`: reopen it with `Inventory.AssemblyOrder.Reopen` first.

`Inventory.AssemblyOrder.Create`, `Post` and `PreviewPost` refuse a `quantityToAssemble` above the quantity that is left with `InvalidParameter`. `Create` also refuses a `variantCode`, `unitOfMeasureCode` or `binCode` that does not exist with `RecordNotFound`. No order is created or changed.

`Inventory.AssemblyOrder.Post` and `PreviewPost` also refuse a `quantityToAssemble` of 0 or below with `InvalidParameter`. Leave `quantityToAssemble` out to use the quantity saved on the order; `null` and `""` count as left out. `Create` still ignores 0 or below and creates the order with the whole quantity to assemble.

`Inventory.AssemblyOrder.Create` and `Inventory.AssemblyOrder.RefreshLines` answer with `warnings`, an array of texts that is always present. It is empty when there is nothing to tell. When a component line is due before the work date it holds one text, in the language of the request, with both dates as YYYY-MM-DD:

```json
{"status":"Success","documentNo":"AO000456","warnings":["The due date 2028-01-26 is before the work date 2028-01-27 on one or more component lines."]}
```

The order and its lines are stored as usual. Business Central's own message box is not shown. Bifrost Foundation can add its own warnings to the same array, as objects with `code` and `message`.

`description` accepts up to 100 characters. A nonempty value is stored on the assembly order and returned unchanged, whether `refreshLines` is omitted, `true` or `false`. Posting carries it to the posted assembly header. An omitted or empty description uses the item's description. Component lines still follow the item's BOM when refreshed.

## Save an item reference

```json
{"type":"Inventory.ItemReference.Set","data":{"itemNo":"1000","referenceType":"barCode","referenceNo":"5901234123457","description":"Case barcode"}}
```

Use `BIFROST Full ori`. The Item Reference domain switch only decides whether the type is listed. The item must exist. Supply `variantCode` and `unitOfMeasure` when needed; an omitted unit uses the item's base unit. `referenceType` accepts `barCode`, `customer`, `vendor` or `blank`. Customer and vendor references require the matching `referenceTypeNo`.

Omitted descriptions and validity dates retain their saved values. Send `startingDate` and `endingDate` as `yyyy-mm-dd`, or an empty string to clear them. A reference already assigned to another item returns `ConflictingIdentifiers` and a `nextStep`. Generic writes to Item Reference (table 5777) are refused and name this dedicated type. Use `Inventory.ItemReference.Resolve` to read back the saved reference. When you send a list in `references` and one entry cannot be used, the whole call is refused and `parameter` names the entry, counted from 1, for example `references[2]` or `references[2].referenceType`. Runtime catalogue descriptions and errors are available in English and Icelandic.

## Reservations

- `Inventory.Reservation.Get` reads by item (`subject` or `itemNo`), by source line (`sourceType` + `sourceNo`, optionally `sourceSubtype` and `sourceLineNo`) or by `entryNo`. Filters sent together all apply. Quantities keep the sign Business Central stores. An unknown `entryNo` is `RecordNotFound`.
- `Inventory.Reservation.Create` reserves for one source line through Reservation Management. A closed sales line (outstanding quantity 0) is `PreconditionFailed`. Optional `lotNo`, `serialNo` and `packageNo` select matching supply. To pin one positive, open inventory entry, send `itemLedgerEntryNo`; conflicting tracking or insufficient unreserved quantity refuses the whole selected-entry request.

```json
{"type":"Inventory.Reservation.Create","data":{"sourceType":37,"sourceNo":"SO-1001","sourceLineNo":10000,"quantity":2,"itemLedgerEntryNo":8842,"lotNo":"LOT-A"}}
```

Create supports Sales Line (37), Purchase Line (39), Transfer Line (5741), Assembly Header (900), Assembly Line (901), Service Line (5902), Prod. Order Line (5406), Prod. Order Component (5407), Item Journal Line (83), and Job Planning Line (1003, a project planning line). For a project planning line send `sourceType` 1003, `sourceNo` (project number), `sourceTaskNo` (task number) and `sourceLineNo` (planning line number); only item lines with Usage Link on in a project that is not completed can be reserved, otherwise the request is refused with a `nextStep`. `Inventory.Reservation.Cancel` takes the same four keys and uses the native cancel. For journals, send `sourceNo` as the template and `sourceBatchName` as the batch, with the entry type in `sourceSubtype`; only 4 (Transfer) can be reserved. For production, send the status ordinal in `sourceSubtype` and the parent line in `sourceProdOrderLine`; `sourceLineNo` is 0 for an output line and the component line number for a component. Assembly headers also use `sourceLineNo:0`. Use the same source pointer for Get or Cancel, omitting blank optional parts. Business Central reserves only item journal lines with entry type Transfer. Create refuses any other journal line with `InvalidParameter` on `sourceSubtype`, whatever `sourceSubtype` was sent, before it checks `itemNo` and `locationCode`; nothing is written.

A `serialNo` request must represent exactly one base unit, including conversion from the source unit of measure.

Without `itemLedgerEntryNo`, the existing general-supply path may return a partial quantity as `Success` with `fullAutoReservation:false`. Read `quantity` and `requestedQuantity` before treating a reservation as complete.
- `Inventory.Reservation.Cancel` cancels one reservation pair by `entryNo`, or every reservation of a source line in one transaction. A line without reservations answers Success with `entriesCancelled` 0.

## Enabling a domain

An administrator uses **Inventory Setup** in the Business Central Web Client to enable a domain
for the current company. The **Inv. Posting Gate** permission set (Icelandic: **Bókunarhlið birgða**)
grants access to this page and its settings. Outside setup mode `Data.Records.Set` cannot change this
protected setup, including with `force`; an integration caller must ask the administrator.

## Setup mode

While Foundation setup mode is active for an approved session source, `Data.Records.Set` can write Item Unit Price,
Unit Cost, Standard Cost and Last Direct Cost, Price List Header and Line, Item Category, Item Attribute, Item Attribute
Value, Item Attr. Value Translation, Item Attribute Value Mapping, Item Variant, Item Reference, Stockkeeping Unit and
Inventory Setup. Business Central validation, the caller's permissions and explicit Field Access rows still apply.

- Reservation Entry, Tracking Specification and the two Item Charge Assignment tables stay closed.
- A new item attribute cannot be inserted with `Data.Records.Set` (Business Central requires the name at insert); use
  `Inventory.AttributeDefinition.Create`. Existing attributes can be updated.
- Take over price lists as Draft (header and lines), then set the header Status to Active.
- A new stockkeeping unit holds the values that the caller sends. Use `Inventory.SKU.Create` to start from the item.
Every domain switch is **off by default**, and a company without a setup row counts as off. The switches only decide which
message types the MCP server **lists**; a type that is called is never refused because its switch is off, and the existing
permission checks still apply. Choose **Suggest Setup** on Inventory Setup (or in the setup wizard) to read the Business Central
setup: it shows per domain whether it would turn the domain on or leave it off, and why, and applies the proposal only after you
confirm. It never turns a switch off, so running it again gives the same result. Transfer Orders needs an in-transit location
(Use As In-Transit) and at least two other locations; Assembly an assembly BOM; Item Tracking an item that uses an item tracking
code; Item Charge an item charge; Inventory Period an inventory period; every other domain needs at least one item. Install and
upgrade run the same suggestion once per company, without confirmation, and only for a company that has no setup row yet; an
existing row is never changed.

When an item has an item tracking code and Item Tracking is off, Inventory Setup shows a notification when it is opened. The
switch is not turned on automatically. `Inventory.Tracking.Assign` accepts `expirationDate`; if the item tracking code requires a
manual expiration date and it was left out, remove the tracking with `Inventory.Tracking.Delete`, assign again with the date and
post.

## Statistics and counting compatibility

Assembly and transfer statistics are read-only **requests**: they retain their published Inbound
direction and declare a read effect. They do not post or update documents. In an assembly statistics
response, `status` is the call result and the existing `status_` field is the order status. Clients
must continue to use that field; it is retained for backward compatibility.

`Inventory.PhysInventory.RecordCount` takes a `counts` array. The legacy
`Inventory.PhysInventory.Record` also accepts a single `lineNo` and `quantity` when `counts` is
absent. Their help describes the shared operation and explicitly identifies these differences.
Neither call posts the journal.

Attribute creation accepts `overwrite` **inside an object in `attributes`**, not at the request
root. Use that flag intentionally to replace an existing value, or use
`Inventory.Attribute.Update`. Help examples use the registered `Inventory.Attribute.*` names.

## Create a transfer order from a staged file

`Inventory.TransferOrder.Create` takes at most 200 `lines`. For more lines, or for line fields that `lines` does not offer, stage a JSON file (for example with `Data.Content.Convert`, `output` `staged`) and send its `stagingId` instead:

```json
[{"fields":{"ItemNo_":"XITEM","Quantity":"2","Description2":"Pallet 7"}}]
```

```json
{"type":"Inventory.TransferOrder.Create","data":{"transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true,"stagingId":"6f1c2b0e-3a5d-4c1e-9b7a-2d4e6f8a0b1c","output":"staged"}}
```

- `ItemNo_` and `Quantity` are required in every record. The field names are the jsonNames of the Transfer Line table.
- Every record is checked before the order is created. After a refusal nothing is written and the file is kept; after success the file is gone.
- A record may not send values that come from the header, or fields that Business Central maintains. The help of the message type lists them.
- `output` `staged` stores the created lines in a new staged file. It also works with `lines`. The answer then has `noOfLines`, `staged` and the new `stagingId` instead of the lines.

## Select a transfer order

`subject` is not used by `Inventory.TransferOrder.Create`. `Release`, `Reopen`, `Post`, `PreviewPost` and `Statistics` take the order number or its SystemId in `subject`, or in `data` as `documentNo` or `systemId`; every identifier that is sent must find the same order.

## Post part of a transfer order

Send `Inventory.TransferOrder.Ship` with this data:

```json
{"documentNo":"XTRANSFER","expectedCount":1,"lines":[{"lineNo":10000,"qtyToShip":3}]}
```

The result includes `postedShipmentNo`. For receipt, use `Inventory.TransferOrder.Receive` with `qtyToReceive`; the result includes `postedReceiptNo`. Both also return `status`, `documentNo`, `postingDate`, `postedShipmentNo`, `postedReceiptNo` and `orderDeleted`; the unused posted number is empty. A final receipt can remove the completed order and still returns its posted number.

`expectedCount` counts transfer orders, so send 1 regardless of line count or quantity. Send 1–200 distinct existing top-level lines with positive JSON numbers. Ship cannot exceed quantity minus quantity shipped; Receive cannot exceed quantity shipped minus quantity received. Omitted lines are not posted. Duplicate lines, invalid or excessive quantities return `InvalidLine` with `nextStep`. Direct transfers return `PreconditionFailed`: use `Inventory.TransferOrder.Post` for those. Native posting errors roll back the quantity changes and posting entries. Success commits and ignores Omit Commit; inspect posted state before retrying.

Both operations require the Transfer Orders domain and the existing write and posting permissions. Runtime help and refusals are available in English and Icelandic.

## Bóka hluta flutningspöntunar

Sendu `Inventory.TransferOrder.Ship` með `documentNo`, `expectedCount: 1` og `lines` sem inniheldur `lineNo` og `qtyToShip`. Svarið skilar `postedShipmentNo`. Notaðu `Inventory.TransferOrder.Receive` með `qtyToReceive` fyrir móttöku; svarið skilar `postedReceiptNo`.

`expectedCount` telur flutningspantanir, ekki línur eða magn. Sendu 1–200 aðskildar aðallínur með jákvæðu tölulegu magni innan eftirstöðva. Móttaka má ekki fara yfir afhent en ómóttekið magn. Línur sem er sleppt eru ekki bókaðar. Ógildar línur skila `InvalidLine` með `nextStep`. Beinir flutningar nota `Inventory.TransferOrder.Post`. Villur í innbyggðri bókun afturkalla breytingar; heppnuð bókun er vistuð og hunsar Omit Commit. Lokamóttaka getur eytt fullgerðri pöntun en skilar samt númeri bókaðrar móttöku.

Foundation publishes JSON contract chapters in English in every locale. The discovery selection description also defines the counting unit in the caller’s language (1033/1039); the app ships Icelandic XLF for all labels.

## Unknown data keys

`Inventory.Reservation.Get`, `TransferOrder.Statistics`, `TransferOrder.PreviewPost`, `Valuation.Get`, `Reclassification.PreviewPost`, `Revaluation.Calculate`, `Tracking.Get`, `TrackingAvailability.Get`, `TrackingInfo.Get` and `Transfer.UndoReceipt` refuse a `data` key they do not read with `UnknownParameter`, before any record is read or changed. `parameter` and `received` name the first such key and `expected` lists the allowed keys. `Tracking.Get` also checks the keys inside `source`. The refusal carries no unknown-key warning.
