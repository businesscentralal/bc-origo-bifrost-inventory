# Maintain and activate a price list

**Precondition:** the Business Central feature **New sales pricing experience** must be enabled on the **Feature Management** page and its data update finished. It is off in a new Business Central 29 company, and it cannot be turned off again. While it is off, Business Central does not use price lists, so `Price.List.Set` and `Price.List.Activate` answer `PreconditionFailed` for sales and purchase lists and write no price-list header, line or status. The check runs after the permission, licence and request checks and before the list is read.

```json
{"type":"Price.List.Set","data":{"code":"AGENT-SALES","priceType":"Sales","description":"Agent sales prices","lines":[{"lineNo":10000,"assetType":"Item","productNo":"1000","unitOfMeasureCode":"PCS","minimumQuantity":2,"unitPrice":25.5,"lineDiscountPercent":5,"startingDate":"2026-01-01","endingDate":"2026-12-31"}]}}
```

Set creates or updates a Draft list using native table validation. It upserts lines by `lineNo`; omitted lines are preserved. It never deletes a line or activates a list.

| Key | Meaning |
|---|---|
| `code` | Required non-empty price-list code, at most 20 characters. No subject or tableView selector. |
| `priceType` | Required `Sales` or `Purchase`. Cannot change an existing list's price type. |
| `sourceType`, `sourceNo` | Sales defaults to `All Customers`, Purchase to `All Vendors`. Use `Customer` or `Vendor` and the corresponding number for a specific partner. A number that does not exist is refused (see below). |
| `description`, `currencyCode` | Optional native header fields (250 and 10 characters). Empty currency means local currency. |
| `startingDate`, `endingDate` | Optional header defaults in `yyyy-mm-dd` format. Native default-update rules apply. |
| `lines` | Array of 1..200 objects. Send exactly one of `lines` and `stagingId`. Every object requires a unique positive integer `lineNo` and `productNo` (at most 20 characters). |
| `lines[].assetType` | New lines default to `Item`. Also accepts `Resource`, `Resource Group`, `Item Discount Group`, `G/L Account`. Native asset validation applies. |
| `lines[].unitOfMeasureCode` | Optional native unit, at most 10 characters. |
| `lines[].minimumQuantity` | Optional nonnegative JSON number. |
| `lines[].unitPrice` | Optional nonnegative JSON number. Maps to **Unit Price** on sales lists and **Direct Unit Cost** on purchase lists. |
| `lines[].lineDiscountPercent` | Optional JSON number from 0 through 100. |
| `lines[].startingDate`, `lines[].endingDate` | Optional native line validity dates. |
| `stagingId` | The id of your own staged file with the lines, instead of `lines`. No fixed limit on the number of records. See [Lines from a staged file](#lines-from-a-staged-file). |
| `output` | `inline` (default) or `staged`. With `staged` the answer also has `staged` and the `stagingId` of a new file, `price-list-lines.json`, with `{"lineNo":10000,"created":true}` for each written line. Works with `lines` and `stagingId`. |

Unknown keys and wrong JSON scalar types are refused. Omitted fields on an unchanged product are preserved. Changing the asset or header defaults follows native Business Central rules. A native error in a normal call rolls back the entire upsert, including earlier lines. An `Omit Commit` caller owns the transaction and must roll it back on error.

A `sourceNo` that does not exist is refused with `RecordNotFound` before the list is created or changed. `parameter` is `sourceNo`, `received` is the number that was sent, and the text names the source type and the number. The type is `sourceType`, otherwise the type of the existing list. This also covers a type that was set on the **Price Lists** page, such as Customer Price Group. The number that is already stored on the list is accepted again without a lookup. A blank `sourceNo` is not checked here; native validation decides. `sourceNo` is checked before the lines.

A `productNo` that does not exist is refused with `RecordNotFound` before the list is created or changed. `parameter` is `productNo`, `received` is the number that was sent, and the text names the line and the product type. The type is `assetType`, otherwise the type of the existing line, otherwise `Item`. If one of several lines is wrong, the whole call is refused and nothing is written.

### Lines from a staged file

Stage a JSON file with a bare array of records, for example with `Data.Content.Convert` and `output` `staged`, and send its `stagingId`:

```json
[{"fields":{"LineNo_":10000,"ProductNo_":"1000","VariantCode":"RED","UnitPrice":25.5}}]
```

```json
{"type":"Price.List.Set","data":{"code":"AGENT-SALES","priceType":"Sales","stagingId":"6f1c2b0e-3a5d-4c1e-9b7a-2d4e6f8a0b1c"}}
```

- The field names are the jsonNames of the Price List Line table, as `Data.Records.Get` returns them.
- `LineNo_` (from 1, unique in the file) and `ProductNo_` are required in every record. `LineNo_` selects the line to add or change.
- Other fields of the line may be sent, also fields that `lines` does not offer. On a sales list the price is `UnitPrice`, on a purchase list `DirectUnitCost`.
- Refused in a record: the fields of the price list (`PriceListCode`, `PriceType`, `SourceGroup`, `SourceType`, `SourceNo_`, `ParentSourceNo_`, `SourceID`, `AssigntoNo_`, `AssigntoParentNo_`, `Status`), the second names `AssetNo_`, `AssetID`, `VariantCodeLookup` and `UnitofMeasureCodeLookup`, and the price fields of the other price type.
- A record that repeats the product of its line keeps the values that it does not send, as `lines` does.
- All records are checked before anything is written, and all problems are answered together with `stagingId[n].fields.<jsonName>` as `parameter`. After a refusal or an error nothing is written and the file is kept. After success the file is gone.

```json
{"type":"Price.List.Activate","data":{"code":"AGENT-SALES"}}
```

Activate requires a non-empty Draft list. It uses **Price List Management** to verify all lines and detect duplicates inside the list and against other price lists. It then uses native header status validation to activate the header and its lines. It does not post or change existing documents.

A duplicate refusal returns `PreconditionFailed`, localized `nextStep`, and `conflicts[]` entries with `code` and `lineNo`. Both the selected list and conflicting foreign list are identified. No duplicate is deleted or automatically resolved. Review the lines on the Price Lists page and correct them before retrying.

Success returns `priceListCode`, `priceListStatus` and `linesWritten` (Set) or `linesActivated` (Activate). Set also returns `created` and `priceType`. Missing activation lists answer `RecordNotFound`. So does Set when `sourceNo` does not exist for the source type, or when a `productNo` does not exist for the product type of its line (see above). A company with the feature off, and non-Draft or empty activation lists, answer `PreconditionFailed`. Invalid requests answer `InvalidParameter`; native failures answer `BusinessCentralError`. Every operation refusal supplies a `nextStep`, except an error that Business Central raises for one field of a staged record: `parameter` then names the record and the field.

Both types declare effect `write`, need the **Item Price** domain and write permission on **Price List Header** and **Price List Line**, and use Foundation licensing/version checks. `BIFROST Full ori` grants execution; native table permissions come from the caller. Generic writes to 7000/7001 are restricted even with `force`; generic reads remain available.

`Inventory.Price.Update` still changes only the Item card's Unit Price. Use `Price.List.Set` and `Price.List.Activate` for sales/purchase price lists.

## Viðhald verðlista

**Forsenda:** kveikt verður að vera á Business Central eiginleikanum **New sales pricing experience** á síðunni **Eiginleikastjórnun** og gagnauppfærslu hans verður að vera lokið. Slökkt er á honum í nýju fyrirtæki í Business Central 29 og ekki er hægt að slökkva aftur á honum eftir að kveikt hefur verið á honum. Á meðan slökkt er á honum notar Business Central ekki verðlista. Þá svara `Price.List.Set` og `Price.List.Activate` með `PreconditionFailed`, bæði fyrir sölu- og innkaupaverðlista, og skrifa hvorki verðlistahaus, línu né stöðu. Athugunin er gerð á eftir athugun á heimildum, leyfi og beiðni og áður en listinn er lesinn.

```json
{"type":"Price.List.Set","data":{"code":"AGENT-INNKAUP","priceType":"Purchase","lines":[{"lineNo":10000,"productNo":"1000","unitPrice":19.25}]}}
```

`Price.List.Set` stofnar eða uppfærir sölu- eða innkaupaverðlista í **Drögum** með hefðbundinni sannprófun. Hver lína þarf einkvætt jákvætt heiltölugildi `lineNo` og `productNo`. Listi þarf 1..200 línur í `lines`. Einnig má senda línurnar í vistaðri skrá með `stagingId` og þá er fjöldinn ekki takmarkaður. Línum sem er sleppt er ekki eytt. `unitPrice` merkir einingarverð á sölulista og **beinan einingarkostnað** á innkaupalista. Tölur eru JSON-tölur og dagsetningar nota `yyyy-mm-dd`.

Ef `sourceNo` er ekki til svarar `Price.List.Set` með `RecordNotFound` áður en listinn er stofnaður eða honum breytt. `parameter` er `sourceNo`, `received` er númerið sem var sent og textinn nefnir tegundina og númerið. Tegundin er `sourceType`, annars tegund listans sem er til. Þetta á líka við um tegund sem var valin á síðunni **Verðlistar**, til dæmis verðflokk viðskiptamanna. Númeri sem er þegar á listanum er tekið aftur án uppflettingar. Autt `sourceNo` er ekki athugað hér heldur ræður hefðbundin sannprófun. `sourceNo` er athugað á undan línunum.

Ef `productNo` er ekki til svarar `Price.List.Set` með `RecordNotFound` áður en listinn er stofnaður eða honum breytt. `parameter` er `productNo`, `received` er númerið sem var sent og textinn nefnir línuna og tegundina. Tegundin er `assetType`, annars tegund línunnar sem er til, annars `Item`. Ef ein lína af mörgum er röng er öllu kallinu hafnað og ekkert er skrifað.

### Línur úr vistaðri skrá

Vistaðu JSON-skrá með fylki af færslum, til dæmis með `Data.Content.Convert` og `output` `staged`, og sendu `stagingId` hennar í stað `lines`:

```json
[{"fields":{"LineNo_":10000,"ProductNo_":"1000","VariantCode":"RED","UnitPrice":25.5}}]
```

- Heiti reitanna eru jsonName-heiti töflunnar Price List Line, eins og `Data.Records.Get` skilar þeim.
- `LineNo_` (frá og með 1, einkvætt í skránni) og `ProductNo_` verða að vera í hverri færslu. `LineNo_` velur línuna sem er bætt við eða breytt.
- Senda má aðra reiti línunnar, líka reiti sem `lines` býður ekki. Verðið er í `UnitPrice` á sölulista og í `DirectUnitCost` á innkaupalista.
- Færsla má ekki senda reiti sem tilheyra verðlistanum, svo sem `PriceType`, `SourceNo_` og `Status`, ekki `AssetNo_`, `AssetID`, `VariantCodeLookup` eða `UnitofMeasureCodeLookup`, og ekki verðreiti hinnar verðtegundarinnar.
- Færsla sem endurtekur vöru línunnar heldur þeim gildum sem hún sendir ekki, eins og `lines` gerir.
- Allar færslur eru athugaðar áður en nokkuð er skrifað. Öllum villum er svarað í einu og `parameter` er `stagingId[n].fields.<jsonName>`. Eftir höfnun eða villu er ekkert skrifað og skráin er ekki notuð. Þegar kallið tekst er skránni eytt.
- Með `output` `staged` fær svarið `stagingId` nýrrar skrár, `price-list-lines.json`, með línunúmeri hverrar línu og hvort hún var stofnuð.

`Price.List.Activate` yfirfer allar línur, leitar að tvíteknum verðum innan listans og gagnvart öðrum listum og virkjar haus og línur með hefðbundinni stöðusannprófun. Árekstur svarar `PreconditionFailed`, `nextStep` á íslensku og `conflicts[]` með verðlistakóða (`code`) og línunúmeri (`lineNo`). Ekkert er leyst eða fjarlægt sjálfkrafa. Yfirfarðu listann á síðunni **Verðlistar**, leiðréttu árekstra og reyndu aftur.

Kveikt verður að vera á sviðinu **Vöruverð** og kallandi þarf skrifheimild á verðlistahausa og verðlistalínur. Almenn skrif í töflur 7000/7001 eru lokuð; lestur er áfram leyfður. Báðar tegundir lýsa áhrifunum `write`; þær bóka ekki og breyta ekki skjölum sem eru til. Venjuleg mistök bakfæra allt kallið. Kallandi með `Omit Commit` ber sjálfur ábyrgð á bakfærslu við villu.
