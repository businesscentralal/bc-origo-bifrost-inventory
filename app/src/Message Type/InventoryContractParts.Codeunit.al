namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>Builds shared contract chapters for the Inventory message types.</summary>
codeunit 10076919 "Inventory Contract Parts ori"
{
    Access = Internal;

    var
        AttributeGetOverviewLbl: Label 'Reads attribute definitions and assigned values for one or more Items without changing Business Central data.', Comment = 'is-IS=Les eigindaskilgreiningar og úthlutuð gildi fyrir eina eða fleiri vörur án þess að breyta gögnum í Business Central.';
        AttributeCreateOverviewLbl: Label 'Assigns one or more attribute values to an Item. Existing equal mappings are idempotent; set attributes[].overwrite to true or use Inventory.Attribute.Update to change an existing value.', Comment = 'is-IS=Úthlutar einu eða fleiri eigindagildum á vöru. Fyrirliggjandi tengingar með sama gildi eru óbreyttar; stilltu attributes[].overwrite á true eða notaðu Inventory.Attribute.Update til að breyta fyrirliggjandi gildi.';
        AttributeUpdateOverviewLbl: Label 'Changes existing Item attribute mappings and returns the resulting values. Use Inventory.Attribute.Create when a mapping does not exist.', Comment = 'is-IS=Breytir fyrirliggjandi eigindatengingum vöru og skilar gildunum eftir breytingu. Notaðu Inventory.Attribute.Create þegar tengingu vantar.';
        AttributeDefinitionOverviewLbl: Label 'Creates an Item Attribute definition and optional Option values independently of an Item.', Comment = 'is-IS=Stofnar eigindaskilgreiningu fyrir vörur og valfrjáls valkostagildi án tengingar við tiltekna vöru.';
        TransferCreateOverviewLbl: Label 'Creates a Transfer Order header and optional lines. The call allocates a new document number and is not idempotent.', Comment = 'is-IS=Stofnar haus flutningspöntunar og valfrjálsar línur. Kallið úthlutar nýju skjalanúmeri og endurtekið kall stofnar nýtt skjal.';
        TransferReleaseOverviewLbl: Label 'Releases an open Transfer Order so it can be posted.', Comment = 'is-IS=Útgefur opna flutningspöntun svo hægt sé að bóka hana.';
        TransferReopenOverviewLbl: Label 'Reopens a released Transfer Order so it can be edited again.', Comment = 'is-IS=Opnar útgefna flutningspöntun aftur svo hægt sé að breyta henni.';
        TransferPostOverviewLbl: Label 'Posts a Transfer Order as Ship, Receive or direct transfer and writes the corresponding inventory documents and ledger entries.', Comment = 'is-IS=Bókar flutningspöntun sem afhendingu, móttöku eða beinan flutning og stofnar samsvarandi birgðaskjöl og færslur.';
        TransferPreviewOverviewLbl: Label 'Simulates Transfer Order posting, returns predicted entries and always rolls back the transaction.', Comment = 'is-IS=Hermir eftir bókun flutningspöntunar, skilar fyrirhuguðum færslum og afturkallar alltaf gagnagrunnsbreytingarnar.';
        TransferStatisticsOverviewLbl: Label 'Reads Transfer Order line counts, quantities, parcels, weights and volume without writing data.', Comment = 'is-IS=Les línufjölda, magn, pakkafjölda, þyngd og rúmmál flutningspöntunar án þess að breyta gögnum.';
        AssemblyCreateOverviewLbl: Label 'Creates an Assembly Order for a parent Item and optionally refreshes its component lines from the BOM.', Comment = 'is-IS=Stofnar samsetningarpöntun fyrir yfirvöru og endurnýjar valfrjálst íhlutalínur úr uppskrift hennar.';
        AssemblyRefreshOverviewLbl: Label 'Refreshes Assembly Order component lines from the parent Item BOM.', Comment = 'is-IS=Endurnýjar íhlutalínur samsetningarpöntunar úr uppskrift yfirvöru.';
        AssemblyReleaseOverviewLbl: Label 'Releases an open Assembly Order so it can be posted.', Comment = 'is-IS=Útgefur opna samsetningarpöntun svo hægt sé að bóka hana.';
        AssemblyReopenOverviewLbl: Label 'Reopens a released Assembly Order so it can be edited again.', Comment = 'is-IS=Opnar útgefna samsetningarpöntun aftur svo hægt sé að breyta henni.';
        AssemblyPostOverviewLbl: Label 'Posts an Assembly Order and returns the posted document number.', Comment = 'is-IS=Bókar samsetningarpöntun og skilar númeri bókaða skjalsins.';
        AssemblyPreviewOverviewLbl: Label 'Simulates Assembly Order posting and returns predicted entries without committing changes.', Comment = 'is-IS=Hermir eftir bókun samsetningarpöntunar og skilar fyrirhuguðum færslum án þess að vista breytingar.';
        AssemblyStatisticsOverviewLbl: Label 'Reads Assembly Order header, line-count and cost statistics without writing data.', Comment = 'is-IS=Les haus, línufjölda og kostnaðartölfræði samsetningarpöntunar án þess að breyta gögnum.';
        AttributeCreateNotesLbl: Label 'Attribute values are typed according to the definition. Set createValueIfMissing on an attribute object when an Option value may need to be created. Blocked items require allowBlocked.', Comment = 'is-IS=Eigindagildi fylgja gagnategund skilgreiningarinnar. Stilltu createValueIfMissing á eigindahlut þegar stofna þarf valkostagildi. Lokaðar vörur krefjast allowBlocked.';
        AttributeUpdateNotesLbl: Label 'Update is intentionally limited to mappings that already exist. The operation is isolated through its write process.', Comment = 'is-IS=Uppfærsla nær aðeins til tenginga sem þegar eru til. Aðgerðin fer fram í aðskildu skrifferli.';
        TransferCreateNotesLbl: Label 'The request is all-or-nothing. When lines are supplied, field names are camelCase and the line limit is 200. The limit applies to lines, not to stagingId. Dates use YYYY-MM-DD.', Locked = true;
        TransferStagedNotesLbl: Label 'With stagingId, ItemNo_ and Quantity are required in every record; a Quantity of 0 is allowed. The record field names are the jsonNames of the Transfer Line table (Help.Fields.Get), not the camelCase names of lines. The parameters of the request set the header, so a record may not send %1 (InvalidParameter). Business Central fills in %2 by posting or by calculation from other fields on the line, so a record may not send them (PermissionDenied). A problem found by the checks uses no document number. When Business Central refuses a line later, no order remains, but the number can be lost if the number series allows gaps.', Comment = '%1 = the fields of the header, %2 = the fields that Business Central maintains', Locked = true;
        TransferPostNotesLbl: Label 'Non-direct orders require postingType Ship or Receive; ShipReceive is refused. Direct transfers ignore postingType. In BC 29, posting and preview use the order''s Direct Transfer Posting Type; later Inventory Setup changes do not change an existing order''s posting mode. BC 28 uses the Inventory Setup direct-transfer posting configuration as a fallback. A Receive that receives the last quantity deletes the transfer order; the response is still Success with postedReceiptNo and orderDeleted true. The call commits: it commits the transaction before posting starts, Business Central''s own posting commits as well, and Omit Commit is not honoured, so a successful posting cannot be rolled back. It requires Inv. Posting Gate in addition to the Bifrost "Full Access" permission set. Use Inventory.TransferOrder.PreviewPost first to see the entries.', Comment = 'is-IS=Pantanir án beins flutnings krefjast postingType Ship eða Receive; ShipReceive er hafnað. Beinir flutningar hunsa postingType. Í BC 29 nota bókun og forskoðun bókunartegund beins flutnings úr pöntuninni; síðari breytingar á birgðagrunni breyta ekki bókunarham fyrirliggjandi pöntunar. Í BC 28 er bókunarstilling beinna flutninga í birgðagrunni notuð til vara. Móttaka sem tekur við síðasta magninu eyðir millifærslupöntuninni; svarið er samt Success með postedReceiptNo og orderDeleted true. Kallið vistar breytingar: það vistar færslu áður en bókun hefst, bókun Business Central vistar einnig og Omit Commit er ekki virt, svo ekki er hægt að afturkalla heppnaða bókun. Það krefst heimildasafnsins „Bókunarhlið birgða“ auk „Aðgangur að öllum hlutum“ í Bifröst. Notaðu Inventory.TransferOrder.PreviewPost fyrst til að sjá færslurnar.';
        TransferPreviewNotesLbl: Label 'A successful preview includes rollback true and leaves the order and its lines unchanged. It takes no number from the number series of posted transfer shipments and receipts; predictedNumbers shows *** instead of a number. The exception is a direct transfer that is posted as one document: Business Central always takes a number for it. When the number series for posted direct transfers uses the Sequence implementation, that number is not given back, so each such preview can use one number. PreviewPost is an Outbound read operation (previously Inbound); callers must use the read path. Its effect remains read and it remains chargeable.', Locked = true;
        AssemblyCreateNotesLbl: Label 'refreshLines defaults to true. PostingDate defaults to WorkDate when omitted. Quantity must be positive.', Comment = 'is-IS=refreshLines er sjálfgefið true. postingDate er vinnudagsetning þegar henni er sleppt. quantity verður að vera jákvætt.';
        AssemblyPostNotesLbl: Label 'Requires Inv. Posting Gate in addition to the Bifrost "Full Access" permission set. Optional postingDate replaces the posting date, and quantityToAssemble replaces the quantity to assemble on the order. Leave quantityToAssemble out to post the quantity saved on the order; a value of 0 or below is refused. A call that is refused or fails changes nothing: the order, its lines and its item tracking stay as they were before the call, also when the posting fails after it has started, and no entries are posted. A number already taken from a number series is not given back. A successful call commits and Omit Commit is not honoured, so the posting cannot be rolled back afterwards. Use Inventory.AssemblyOrder.PreviewPost first to see the entries.', Locked = true;
        AssemblyPreviewNotesLbl: Label 'The preview is rolled back and does not create posted documents or ledger entries. It takes no number from the number series of posted assembly orders; predictedNumbers shows *** instead of a number. postingDate and quantityToAssemble, when sent, are applied inside that preview and roll back with it, so the stored posting date and quantity to assemble stay unchanged. PreviewPost is an Outbound read operation (previously Inbound); callers must use the read path. Its effect remains read and it remains chargeable.', Locked = true;

    /// <summary>Describes each field of the existing source-bound tracking selector.</summary>
    procedure TrackingSourceParameter() Parameter: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Children: JsonArray;
        SystemIdParameter: JsonObject;
        DirectionParameter: JsonObject;
        SourceLbl: Label 'Existing source record selected by its type and SystemId. Send a source object, not top-level sourceType or sourceNo.', Comment = 'is-IS=Fyrirliggjandi upprunafærsla valin með type og SystemId. Sendu source-hlut, ekki sourceType eða sourceNo á efsta stigi.';
        TypeLbl: Label 'Required source record type: SalesLine, PurchaseLine, TransferLine, AssemblyHeader, AssemblyLine or ItemJournalLine. Use the line SystemId, except AssemblyHeader uses the header SystemId.', Comment = 'is-IS=Áskilin gerð upprunafærslu: SalesLine, PurchaseLine, TransferLine, AssemblyHeader, AssemblyLine eða ItemJournalLine. Notaðu SystemId línunnar, nema AssemblyHeader notar SystemId haussins.';
        SystemIdLbl: Label 'Required GUID of the existing source record; a document number or item number is not a SystemId. Replace the placeholder GUID in examples with your own record SystemId.', Comment = 'is-IS=Áskilið GUID fyrirliggjandi upprunafærslu; skjalanúmer eða vörunúmer er ekki SystemId. Skiptu út GUID-dæmisauðkenninu fyrir SystemId eigin færslu.';
        DirectionLbl: Label 'Optional Outbound or Inbound; default Outbound. Selects the shipment or receipt side of TransferLine. Other source types do not use the direction.', Comment = 'is-IS=Valfrjálst Outbound eða Inbound; sjálfgefið Outbound. Velur afhendingar- eða móttökuhlið TransferLine. Aðrar upprunagerðir nota ekki stefnuna.';
    begin
        Parameter := ContractMgt.Parameter('source', 'object', true, SourceLbl);
        Children.Add(ContractMgt.Parameter('type', 'string', true, TypeLbl));
        SystemIdParameter := ContractMgt.Parameter('systemId', 'string', true, SystemIdLbl);
        SystemIdParameter.Add('format', 'guid');
        Children.Add(SystemIdParameter);
        DirectionParameter := ContractMgt.Parameter('transferDirection', 'string', false, DirectionLbl);
        DirectionParameter.Add('default', 'Outbound');
        Children.Add(DirectionParameter);
        Parameter.Add('children', Children);
    end;

    /// <summary>Builds the existing envelope chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetEnvelope(MessageType: Text): JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
        Envelope: JsonObject;
    begin
        if MessageType in ['Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create'] then begin
            Subject.Add('use', 'notUsed');
            Subject.Add('forms', Forms);
            Subject.Add('description', 'The attribute definition is created from data; no subject record is used.');
        end else
            if MessageType = 'Inventory.AssemblyOrder.Create' then begin
                Subject.Add('use', 'notUsed');
                Subject.Add('forms', Forms);
                Subject.Add('description', 'The assembly order is created from data; subject is not used.');
            end else
                if MessageType = 'Inventory.TransferOrder.Create' then begin
                    Subject.Add('use', 'notUsed');
                    Subject.Add('forms', Forms);
                    Subject.Add('description', 'The transfer order is created from data; subject is not used.');
                end else
                    AddRecordSubject(MessageType, Subject, Forms);
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', true);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
        exit(Envelope);
    end;

    local procedure AddRecordSubject(MessageType: Text; var Subject: JsonObject; var Forms: JsonArray)
    begin
        Forms.Add('guid');
        if MessageType.StartsWith('Item.Attribute') or MessageType.StartsWith('Inventory.Attribute') then
            Forms.Add('item no.')
        else
            Forms.Add('document no.');
        Subject.Add('use', 'optional');
        Subject.Add('forms', Forms);
        if MessageType.StartsWith('Item.Attribute') or MessageType.StartsWith('Inventory.Attribute') then
            Subject.Add('description', 'The subject identifies the item by number or SystemId; use data item identifiers when subject is omitted.')
        else
            if MessageType.StartsWith('Inventory.TransferOrder.') then
                Subject.Add('description', 'The subject identifies the transfer order by number or SystemId; use data document identifiers when subject is omitted.')
            else
                Subject.Add('description', 'The subject identifies the assembly order by number or SystemId; use data document identifiers when subject is omitted.');
    end;

    /// <summary>Builds the existing target chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetTarget(MessageType: Text) Target: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        if MessageType in ['Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create', 'Inventory.AssemblyOrder.Create', 'Inventory.TransferOrder.Create'] then
            exit;
        if MessageType in ['Item.Attribute.Get', 'Inventory.Attribute.Get', 'Item.Attribute.Create', 'Inventory.Attribute.Create', 'Item.Attribute.Update', 'Inventory.Attribute.Update'] then begin
            Target.Add(ContractMgt.TargetEntry('subject', 'guid', 'The SystemId of the Item.'));
            Target.Add(ContractMgt.TargetEntry('subject', 'item no.', 'The No. of the Item.'));
            Target.Add(ContractMgt.TargetEntry('data.itemNo', 'item no.', 'The Item No. to read or change.'));
            Target.Add(ContractMgt.TargetEntry('data.itemId, data.id, data.systemId, data.recordSystemId', 'guid', 'The SystemId of the Item. A value that is not a GUID is refused unless the request also has a valid selection; send an item number as data.itemNo.'));
            Target.Add(ContractMgt.TargetEntry('data.tableView', 'table view', 'An Item table view used to resolve one or more Items. Inventory.Attribute.Get returns every Item it resolves to; Create and Update write to the first one.'));
            exit;
        end;
        Target.Add(ContractMgt.TargetEntry('subject', 'guid', 'The SystemId of the document header.'));
        Target.Add(ContractMgt.TargetEntry('subject', 'document no.', 'The No. of the document header.'));
        Target.Add(ContractMgt.TargetEntry('data.systemId, data.recordSystemId, data.id', 'guid', 'The SystemId of the document header.'));
        if MessageType.StartsWith('Inventory.TransferOrder.') then
            Target.Add(ContractMgt.TargetEntry('data.documentNo, data.transferOrderNo, data.no', 'document no.', 'The Transfer Order No.'))
        else
            Target.Add(ContractMgt.TargetEntry('data.documentNo, data.assemblyOrderNo, data.no', 'document no.', 'The Assembly Order No.'));
    end;

    /// <summary>Builds the parameters chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetParameters(MessageType: Text) Parameters: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        StagedLines: Codeunit "Staged Lines ori";
        Parameter: JsonObject;
    begin
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    AddItemKeys(false, Parameters);
                    Parameters.Add(ContractMgt.Parameter('includeUnassigned', 'boolean', false, 'Include defined attributes with no value assigned to the item. Default false.'));
                    Parameters.Add(ContractMgt.Parameter('attributeNames', 'array', false, 'Array of attribute names; only attributes with exactly these names are returned. When attributeIds is sent as well, only attributeNames is applied. A value that is not an array of non-blank names is refused with InvalidParameterFormat.'));
                    Parameters.Add(ContractMgt.Parameter('attributeIds', 'array', false, 'Array of numeric attribute ids; only these attributes are returned. Ignored when attributeNames is sent. An entry that is not a whole number, or a value that is not an array, is refused with InvalidParameterFormat.'));
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                begin
                    AddItemKeys(true, Parameters);
                    Parameter := ContractMgt.Parameter('attributes', 'array', true, 'Attribute objects containing name or attributeId and value, numericValue or dateValue. Each object may set overwrite (default false) and createValueIfMissing (default false for missing Option values).');
                    Parameter.Add('children', AttributeChildren(true));
                    Parameters.Add(Parameter);
                    Parameters.Add(ContractMgt.Parameter('allowBlocked', 'boolean', false, 'Allow writing to a blocked item. Default false.'));
                end;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                begin
                    AddItemKeys(true, Parameters);
                    Parameter := ContractMgt.Parameter('attributes', 'array', true, 'Existing mapping objects containing name or attributeId and value, numericValue or dateValue. Each object may set createValueIfMissing (default false for missing Option values).');
                    Parameter.Add('children', AttributeChildren(false));
                    Parameters.Add(Parameter);
                    Parameters.Add(ContractMgt.Parameter('allowBlocked', 'boolean', false, 'Allow writing to a blocked item. Default false.'));
                end;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                begin
                    Parameters.Add(ContractMgt.Parameter('name', 'string', true, 'The new attribute definition name.'));
                    Parameters.Add(ContractMgt.Parameter('type', 'string', true, 'Option, Text, Integer, Decimal or Date (not case-sensitive).'));
                    Parameters.Add(ContractMgt.Parameter('unitOfMeasure', 'string', false, 'Optional unit of measure for the definition.'));
                    Parameters.Add(ContractMgt.Parameter('optionValues', 'array', false, 'Array of text values created as the initial option values. Used only when type is Option; entries that are not plain values (objects, arrays, null) are skipped. Empty, duplicate (not case-sensitive) or longer than 250 characters values are refused before anything is created.'));
                end;
            'Inventory.TransferOrder.Create':
                begin
                    Parameters.Add(ContractMgt.Parameter('transferFromCode', 'string', true, 'Source location code.'));
                    Parameters.Add(ContractMgt.Parameter('transferToCode', 'string', true, 'Destination location code.'));
                    Parameters.Add(ContractMgt.Parameter('directTransfer', 'boolean', false, 'Create a direct transfer without an in-transit location. Default false.'));
                    Parameters.Add(ContractMgt.Parameter('inTransitCode', 'string', false, 'In-transit location. Required when directTransfer is false; not used for a direct transfer.'));
                    Parameters.Add(ContractMgt.Parameter('postingDate', 'string', false, 'Posting date in YYYY-MM-DD format; WorkDate when omitted.'));
                    Parameters.Add(ContractMgt.Parameter('shipmentDate', 'string', false, 'Shipment date in YYYY-MM-DD format. Business Central calculates the receipt date from it, using the shipping time, the warehouse handling times and the calendars. When receiptDate is sent too, the two dates must fit; otherwise the call is refused and nothing is created.'));
                    Parameters.Add(ContractMgt.Parameter('receiptDate', 'string', false, 'Receipt date in YYYY-MM-DD format. Sent without shipmentDate, Business Central calculates the shipment date back from it. When both are sent, they must fit the shipping time, the warehouse handling times and the calendars; without any of these the two dates must be the same day. A pair that does not fit is refused with InvalidParameter, and expected holds the receipt date that fits shipmentDate.'));
                    Parameters.Add(ContractMgt.Parameter('externalDocumentNo', 'string', false, 'External document number.'));
                    Parameter := ContractMgt.Parameter('lines', 'array', false, 'Transfer lines; at most 200. All lines are checked before anything is created. A line may also carry variantCode, the item variant code.');
                    Parameter.Add('children', TransferLineChildren());
                    Parameters.Add(Parameter);
                    StagedLines.AddParameters(Parameters, 'ItemNo_, VariantCode, UnitofMeasureCode, Quantity, ShipmentDate, Description', '');
                end;
            'Inventory.TransferOrder.Release', 'Inventory.TransferOrder.Reopen', 'Inventory.TransferOrder.Statistics':
                AddTransferOrderKeys(Parameters);
            'Inventory.TransferOrder.Post':
                begin
                    AddTransferOrderKeys(Parameters);
                    Parameters.Add(ContractMgt.Parameter('postingType', 'string', false, 'Ship or Receive. Required for a non-direct transfer; ignored for a direct transfer. ShipReceive is refused.'));
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    AddTransferOrderKeys(Parameters);
                    Parameters.Add(ContractMgt.Parameter('postingType', 'string', false, 'Ship or Receive. Required for a non-direct transfer; ignored for a direct transfer.'));
                end;
            'Inventory.AssemblyOrder.Create':
                begin
                    Parameters.Add(ContractMgt.Parameter('itemNo', 'string', true, 'Parent item number.'));
                    Parameters.Add(ContractMgt.Parameter('quantity', 'number', true, 'Assembly order quantity; must be greater than zero.'));
                    Parameters.Add(ContractMgt.Parameter('variantCode', 'string', false, 'Item variant code.'));
                    Parameters.Add(ContractMgt.Parameter('locationCode', 'string', false, 'Location code.'));
                    Parameters.Add(ContractMgt.Parameter('binCode', 'string', false, 'Bin code.'));
                    Parameters.Add(ContractMgt.Parameter('unitOfMeasureCode', 'string', false, 'Unit of measure code.'));
                    Parameters.Add(ContractMgt.Parameter('description', 'string', false, 'Assembly order description, at most 100 characters. When omitted or empty, defaults to the item description.'));
                    Parameters.Add(ContractMgt.Parameter('postingDate', 'string', false, 'Posting date in YYYY-MM-DD format; WorkDate when omitted.'));
                    Parameters.Add(ContractMgt.Parameter('dueDate', 'string', false, 'Due date in YYYY-MM-DD format.'));
                    Parameters.Add(ContractMgt.Parameter('startingDate', 'string', false, 'Starting date in YYYY-MM-DD format.'));
                    Parameters.Add(ContractMgt.Parameter('endingDate', 'string', false, 'Ending date in YYYY-MM-DD format.'));
                    Parameters.Add(ContractMgt.Parameter('quantityToAssemble', 'number', false, 'Optional quantity to assemble; used only when greater than zero.'));
                    Parameters.Add(ContractMgt.Parameter('refreshLines', 'boolean', false, 'Refresh component lines from the BOM. Default true.'));
                end;
            'Inventory.AssemblyOrder.RefreshLines', 'Inventory.AssemblyOrder.Release', 'Inventory.AssemblyOrder.Reopen', 'Inventory.AssemblyOrder.Statistics':
                AddAssemblyOrderKeys(Parameters);
            'Inventory.AssemblyOrder.Post':
                begin
                    AddAssemblyOrderKeys(Parameters);
                    Parameters.Add(ContractMgt.Parameter('postingDate', 'string', false, 'Replacement posting date in YYYY-MM-DD format; the date on the order is used when omitted.'));
                    Parameters.Add(ContractMgt.Parameter('quantityToAssemble', 'number', false, 'Optional quantity to assemble; must be greater than zero, a value of 0 or below is refused. Leave it out to use the quantity saved on the order. Applied together with posting; a refused or failed call leaves the order unchanged.'));
                    AddExpectedCountParameter(CountUnitAssemblyOrder(), Parameters);
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                begin
                    AddAssemblyOrderKeys(Parameters);
                    Parameters.Add(ContractMgt.Parameter('postingDate', 'string', false, 'Replacement posting date in YYYY-MM-DD format, applied inside the rolled-back preview; the stored date is unchanged. The date on the order is used when omitted.'));
                    Parameters.Add(ContractMgt.Parameter('quantityToAssemble', 'number', false, 'Optional quantity to assemble for the preview; must be greater than zero, a value of 0 or below is refused. Leave it out to use the quantity saved on the order. Applied inside the rolled-back preview. The stored quantity is unchanged and nothing is posted.'));
                end;
        end;
    end;

    /// <summary>The keys Foundation's assembly order lookup reads; every identifier that is sent must find the same order.</summary>
    local procedure AddAssemblyOrderKeys(var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', false, 'The assembly order number. Send subject or at least one identifier key; without any of them the call is refused with MissingParameter. Every identifier sent, subject included, must find the same order: one that finds no order is refused with RecordNotFound, and two that find different orders with ConflictingIdentifiers. An empty text counts as not sent.'));
        Parameters.Add(ContractMgt.Parameter('systemId', 'string', false, 'The SystemId (GUID) of the assembly order, instead of subject or documentNo. If subject is sent as well, both must find the same order. A value that is not a GUID is refused with InvalidParameterFormat.'));
        Parameters.Add(ContractMgt.Parameter('assemblyOrderNo', 'string', false, 'Alias of documentNo. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'Alias of documentNo. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'Alias of systemId. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('id', 'string', false, 'Alias of systemId. If subject is sent as well, both must find the same order.'));
    end;

    /// <summary>The keys Foundation's transfer order lookup reads; every identifier that is sent must find the same order.</summary>
    local procedure AddTransferOrderKeys(var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', false, 'The transfer order number. Send subject or at least one identifier key; without any of them the call is refused with MissingParameter. Every identifier sent, subject included, must find the same order: one that finds no order is refused with RecordNotFound, and two that find different orders with ConflictingIdentifiers. An empty text counts as not sent.'));
        Parameters.Add(ContractMgt.Parameter('systemId', 'string', false, 'The SystemId (GUID) of the transfer order, instead of subject or documentNo. If subject is sent as well, both must find the same order. A value that is not a GUID is refused with InvalidParameterFormat.'));
        Parameters.Add(ContractMgt.Parameter('transferOrderNo', 'string', false, 'Alias of documentNo. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('no', 'string', false, 'Alias of documentNo. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'Alias of systemId. If subject is sent as well, both must find the same order.'));
        Parameters.Add(ContractMgt.Parameter('id', 'string', false, 'Alias of systemId. If subject is sent as well, both must find the same order.'));
    end;

    /// <summary>The keys Foundation's item lookup reads, in the order it reads them; the first selection sent applies.</summary>
    local procedure AddItemKeys(ForWrite: Boolean; var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        NoSelectionText: Text;
        TableViewText: Text;
        ReadNoSelectionTxt: Label 'Without any of them every item that is not blocked is returned.', Locked = true;
        ReadTableViewTxt: Label 'Every item it selects is returned.', Locked = true;
        WriteNoSelectionTxt: Label 'Without any of them the call is refused with MissingParameter.', Locked = true;
        WriteTableViewTxt: Label 'The values are written to the first item it selects.', Locked = true;
    begin
        NoSelectionText := ReadNoSelectionTxt;
        TableViewText := ReadTableViewTxt;
        if ForWrite then begin
            NoSelectionText := WriteNoSelectionTxt;
            TableViewText := WriteTableViewTxt;
        end;
        Parameters.Add(ContractMgt.Parameter('itemNo', 'string', false, 'The item number. Not used when subject is sent. One selection applies, the first valid one in the order subject, itemNo, itemId, id, systemId, recordSystemId, tableView. ' + NoSelectionText));
        Parameters.Add(ContractMgt.Parameter('itemId', 'string', false, 'The SystemId (GUID) of the item. Not used when subject or itemNo is sent. A value that is not a GUID, or is all zeros, is refused with InvalidParameterFormat, unless the request also has a valid selection.'));
        Parameters.Add(ContractMgt.Parameter('id', 'string', false, 'Alias of itemId. Not used when subject, itemNo or a valid itemId is sent.'));
        Parameters.Add(ContractMgt.Parameter('systemId', 'string', false, 'Alias of itemId. Not used when subject, itemNo or a valid itemId or id is sent.'));
        Parameters.Add(ContractMgt.Parameter('recordSystemId', 'string', false, 'Alias of itemId. Not used when subject, itemNo or a valid itemId, id or systemId is sent.'));
        Parameters.Add(ContractMgt.Parameter('tableView', 'string', false, 'An Item table view. Not used when subject or another item key selects the item. ' + TableViewText));
    end;

    local procedure AttributeChildren(WithOverwrite: Boolean) Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.Parameter('attributeId', 'integer', false, 'Numeric id of the attribute definition. Tried first when it is not 0; the name is used when no attribute has that id. If both identify existing but different attributes, the request is refused.'));
        Children.Add(ContractMgt.Parameter('name', 'string', false, 'Name of the attribute definition. Send name or attributeId.'));
        Children.Add(ContractMgt.Parameter('attributeName', 'string', false, 'Alias of name; read only when name is empty.'));
        Children.Add(ContractMgt.Parameter('type', 'string', false, 'Optional check: Option, Text, Integer, Decimal or Date. An element whose type differs from the definition, or whose type text is unrecognised, is refused.'));
        Children.Add(ContractMgt.Parameter('value', 'string', false, 'The value as text. Required for Option and Text. For Integer, Decimal and Date it is used when numericValue or dateValue is not sent (decimal point as separator, dates as YYYY-MM-DD).'));
        Children.Add(ContractMgt.Parameter('numericValue', 'number', false, 'Value of an Integer or Decimal attribute; takes precedence over value.'));
        Children.Add(ContractMgt.Parameter('dateValue', 'string', false, 'Value of a Date attribute in YYYY-MM-DD format; takes precedence over value.'));
        Children.Add(ContractMgt.Parameter('createValueIfMissing', 'boolean', false, 'Create the option value when it does not exist. Default false. Only Option attributes need it; Text, Integer, Decimal and Date values are created when missing.'));
        if WithOverwrite then
            Children.Add(ContractMgt.Parameter('overwrite', 'boolean', false, 'Replace a different value the item already has for this attribute. Default false: a different value is refused.'));
    end;

    local procedure TransferLineChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.Parameter('itemNo', 'string', true, 'Item number of the line.'));
        Children.Add(ContractMgt.Parameter('quantity', 'number', true, 'Quantity to transfer.'));
        Children.Add(ContractMgt.Parameter('unitOfMeasureCode', 'string', false, 'Unit of measure code.'));
        Children.Add(ContractMgt.Parameter('shipmentDate', 'string', false, 'Shipment date of the line in YYYY-MM-DD format.'));
        Children.Add(ContractMgt.Parameter('description', 'string', false, 'Line description.'));
    end;

    /// <summary>Builds the response chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetResponse(MessageType: Text) Response: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        StagedLines: Codeunit "Staged Lines ori";
        Fields: JsonArray;
        Field: JsonObject;
        AssemblyWarningsLbl: Label 'Array of texts for the user, always present and empty when there is nothing to tell. One text when a component line is due before the work date; it names the due date and the work date as YYYY-MM-DD. The call has succeeded and the lines are stored. Foundation can add its own warnings after the text, as objects with code and message.', Locked = true;
    begin
        Response.Add('contentType', 'text/json');
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when item attributes were read.'));
                    Field := ContractMgt.ResponseField('items', 'array', 'Items and their attribute values.');
                    Field.Add('children', ItemChildren());
                    Fields.Add(Field);
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the mappings were written.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'The resolved Item No.'));
                    Field := ContractMgt.ResponseField('results', 'array', 'The resulting attribute mappings, including changed and value information.');
                    Field.Add('children', MappingResultChildren(false));
                    Fields.Add(Field);
                end;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the mappings were written.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'The resolved Item No.'));
                    Field := ContractMgt.ResponseField('results', 'array', 'The resulting attribute mappings, with the value before and after the change.');
                    Field.Add('children', MappingResultChildren(true));
                    Fields.Add(Field);
                end;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the definition was created.'));
                    Fields.Add(ContractMgt.ResponseField('attributeId', 'integer', 'The new attribute id.'));
                    Fields.Add(ContractMgt.ResponseField('attributeName', 'string', 'The created definition name.'));
                    Fields.Add(ContractMgt.ResponseField('type', 'string', 'The created definition type.'));
                    Field := ContractMgt.ResponseField('createdValues', 'array', 'Option values created with the definition.');
                    Field.Add('children', CreatedValueChildren());
                    Fields.Add(Field);
                end;
            'Inventory.TransferOrder.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the transfer order was created.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The new Transfer Order No.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The new Transfer Header SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('transferFromCode', 'string', 'Validated source location.'));
                    Fields.Add(ContractMgt.ResponseField('transferToCode', 'string', 'Validated destination location.'));
                    Fields.Add(ContractMgt.ResponseField('inTransitCode', 'string', 'Validated in-transit location.'));
                    Fields.Add(ContractMgt.ResponseField('directTransfer', 'boolean', 'Whether the order is direct.'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('shipmentDate', 'string', 'Shipment date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('receiptDate', 'string', 'Receipt date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('externalDocumentNo', 'string', 'External document number.'));
                    Fields.Add(ContractMgt.ResponseField('statusAfter', 'string', 'The created order status.'));
                    Field := ContractMgt.ResponseField('lines', 'array', 'Created transfer lines when lines or stagingId were supplied. Left out with output staged.');
                    Field.Add('children', TransferLineResponseChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('totals', 'object', 'Created line totals when lines or stagingId were supplied.');
                    Field.Add('children', QuantityTotalChildren());
                    Fields.Add(Field);
                    StagedLines.AddResponseFields(Fields);
                    Fields.Add(ContractMgt.ResponseField('noOfLines', 'integer', 'Number of created lines. Present when stagingId or output staged is used.'));
                    Fields.Add(ContractMgt.ResponseField('stagingConsumed', 'boolean', 'true when the lines came from stagingId: the staged file was used and is gone.'));
                end;
            'Inventory.TransferOrder.Release', 'Inventory.TransferOrder.Reopen':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the status transition completed, or the order already had the target status.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Transfer Order No.'));
                    Fields.Add(ContractMgt.ResponseField('transferFromCode', 'string', 'Source location.'));
                    Fields.Add(ContractMgt.ResponseField('transferToCode', 'string', 'Destination location.'));
                    Fields.Add(ContractMgt.ResponseField('directTransfer', 'boolean', 'Whether the order is direct.'));
                    Fields.Add(ContractMgt.ResponseField('statusBefore', 'string', 'Status before the operation.'));
                    Fields.Add(ContractMgt.ResponseField('statusAfter', 'string', 'Status after the operation.'));
                end;
            'Inventory.TransferOrder.Post':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when posting completed.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The original Transfer Order No.'));
                    Fields.Add(ContractMgt.ResponseField('postingType', 'string', 'Ship, Receive or DirectTransfer.'));
                    Fields.Add(ContractMgt.ResponseField('directTransfer', 'boolean', 'Whether the order was direct.'));
                    Fields.Add(ContractMgt.ResponseField('postedShipmentNo', 'string', 'Posted shipment number when one was created (the direct transfer number for a direct transfer).'));
                    Fields.Add(ContractMgt.ResponseField('postedReceiptNo', 'string', 'Posted receipt number when one was created (the direct transfer number for a direct transfer).'));
                    Fields.Add(ContractMgt.ResponseField('orderDeleted', 'boolean', 'True when the posting completed the order and Business Central deleted it (a full receive or a direct transfer).'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when preview captured entries.'));
                    Fields.Add(ContractMgt.ResponseField('entryCount', 'integer', 'Total predicted entries.'));
                    Fields.Add(ContractMgt.ResponseField('glEntryCount', 'integer', 'Predicted G/L entry count.'));
                    Fields.Add(ContractMgt.ResponseField('rollback', 'boolean', 'Always true; the preview is rolled back.'));
                    Fields.Add(ContractMgt.ResponseField('summary', 'string', 'Human-readable preview summary.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Transfer Order No.'));
                    Fields.Add(ContractMgt.ResponseField('transferFromCode', 'string', 'Source location.'));
                    Fields.Add(ContractMgt.ResponseField('transferToCode', 'string', 'Destination location.'));
                    Fields.Add(ContractMgt.ResponseField('directTransfer', 'boolean', 'Whether the order is direct.'));
                    Fields.Add(ContractMgt.ResponseField('postingType', 'string', 'Ship, Receive or DirectTransfer as previewed.'));
                    Fields.Add(ContractMgt.ResponseField('lcyCode', 'string', 'The local currency code of the company.'));
                    Field := ContractMgt.ResponseField('predictedNumbers', 'object', 'Posted document numbers as the preview shows them. *** stands for a number that is assigned when the order is posted.');
                    Field.Add('children', TransferPredictedChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('totals', 'object', 'Predicted G/L totals when applicable.');
                    Field.Add('children', PreviewTotalsChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('preview', 'array', 'Captured entries grouped by table.');
                    Field.Add('children', PreviewTableChildren());
                    Fields.Add(Field);
                end;
            'Inventory.TransferOrder.Statistics':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when statistics were read.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Transfer Order No.'));
                    Fields.Add(ContractMgt.ResponseField('transferFromCode', 'string', 'Source location.'));
                    Fields.Add(ContractMgt.ResponseField('transferToCode', 'string', 'Destination location.'));
                    Fields.Add(ContractMgt.ResponseField('directTransfer', 'boolean', 'Whether the order is direct.'));
                    Fields.Add(ContractMgt.ResponseField('statusValue', 'string', 'The order status, Open or Released.'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('shipmentDate', 'string', 'Shipment date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('receiptDate', 'string', 'Receipt date in YYYY-MM-DD format.'));
                    Field := ContractMgt.ResponseField('totals', 'object', 'Quantity, parcels, weights, volume and line count.');
                    Field.Add('children', TransferStatisticsChildren());
                    Fields.Add(Field);
                end;
            'Inventory.AssemblyOrder.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the assembly order was created.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The new Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The new Assembly Header SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('variantCode', 'string', 'Item variant code.'));
                    Fields.Add(ContractMgt.ResponseField('description', 'string', 'Assembly order description.'));
                    Fields.Add(ContractMgt.ResponseField('locationCode', 'string', 'Location code.'));
                    Fields.Add(ContractMgt.ResponseField('binCode', 'string', 'Bin code.'));
                    Fields.Add(ContractMgt.ResponseField('unitOfMeasureCode', 'string', 'Unit of measure code.'));
                    Fields.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Assembly quantity.'));
                    Fields.Add(ContractMgt.ResponseField('quantityToAssemble', 'decimal', 'Quantity to assemble.'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('dueDate', 'string', 'Due date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('startingDate', 'string', 'Starting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('endingDate', 'string', 'Ending date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('statusAfter', 'string', 'The created order status.'));
                    Fields.Add(ContractMgt.ResponseField('lineCount', 'integer', 'Assembly component line count.'));
                    Fields.Add(ContractMgt.ResponseField('warnings', 'array', AssemblyWarningsLbl));
                end;
            'Inventory.AssemblyOrder.RefreshLines':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when component lines were refreshed.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Assembly quantity.'));
                    Fields.Add(ContractMgt.ResponseField('linesBefore', 'integer', 'Component line count before refresh.'));
                    Fields.Add(ContractMgt.ResponseField('linesAfter', 'integer', 'Component line count after refresh.'));
                    Fields.Add(ContractMgt.ResponseField('warnings', 'array', AssemblyWarningsLbl));
                end;
            'Inventory.AssemblyOrder.Release', 'Inventory.AssemblyOrder.Reopen':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the status transition completed, or the order already had the target status.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The Assembly Header SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('statusBefore', 'string', 'Status before the operation.'));
                    Fields.Add(ContractMgt.ResponseField('statusAfter', 'string', 'Status after the operation.'));
                end;
            'Inventory.AssemblyOrder.Post':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when posting completed.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The original Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('postedDocumentNo', 'string', 'The posted assembly document number.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('assembledQuantityBefore', 'decimal', 'Quantity already assembled before this posting.'));
                    Fields.Add(ContractMgt.ResponseField('assembleToOrder', 'boolean', 'Whether the order is linked to a sales order (assemble-to-order).'));
                    Fields.Add(ContractMgt.ResponseField('postedSystemId', 'string', 'SystemId of the posted assembly order; only when the posted document was found.'));
                    Fields.Add(ContractMgt.ResponseField('postedQuantity', 'decimal', 'Quantity of the posted assembly order; only when the posted document was found.'));
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when preview captured entries.'));
                    Fields.Add(ContractMgt.ResponseField('entryCount', 'integer', 'Total predicted entries.'));
                    Fields.Add(ContractMgt.ResponseField('glEntryCount', 'integer', 'Predicted G/L entry count.'));
                    Fields.Add(ContractMgt.ResponseField('rollback', 'boolean', 'Always true; the preview is rolled back.'));
                    Fields.Add(ContractMgt.ResponseField('summary', 'string', 'Human-readable preview summary.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('locationCode', 'string', 'Location code.'));
                    Fields.Add(ContractMgt.ResponseField('quantityToAssemble', 'decimal', 'Quantity to assemble on the order.'));
                    Fields.Add(ContractMgt.ResponseField('lcyCode', 'string', 'The local currency code of the company.'));
                    Field := ContractMgt.ResponseField('predictedNumbers', 'object', 'Posted document numbers as the preview shows them. *** stands for a number that is assigned when the order is posted.');
                    Field.Add('children', AssemblyPredictedChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('totals', 'object', 'Predicted G/L totals when applicable.');
                    Field.Add('children', PreviewTotalsChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('preview', 'array', 'Captured entries grouped by table.');
                    Field.Add('children', PreviewTableChildren());
                    Fields.Add(Field);
                end;
            'Inventory.AssemblyOrder.Statistics':
                begin
                    Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when statistics were read.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'The Assembly Order No.'));
                    Fields.Add(ContractMgt.ResponseField('systemId', 'string', 'The Assembly Header SystemId.'));
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'Parent item number.'));
                    Fields.Add(ContractMgt.ResponseField('variantCode', 'string', 'Item variant code.'));
                    Fields.Add(ContractMgt.ResponseField('description', 'string', 'Assembly order description.'));
                    Fields.Add(ContractMgt.ResponseField('locationCode', 'string', 'Location code.'));
                    Fields.Add(ContractMgt.ResponseField('unitOfMeasureCode', 'string', 'Unit of measure code.'));
                    Fields.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Assembly quantity.'));
                    Fields.Add(ContractMgt.ResponseField('quantityToAssemble', 'decimal', 'Quantity to assemble.'));
                    Fields.Add(ContractMgt.ResponseField('assembledQuantity', 'decimal', 'Quantity already assembled.'));
                    Fields.Add(ContractMgt.ResponseField('remainingQuantity', 'decimal', 'Quantity still to assemble.'));
                    Fields.Add(ContractMgt.ResponseField('reservedQuantity', 'decimal', 'Quantity reserved.'));
                    Fields.Add(ContractMgt.ResponseField('assembleToOrder', 'boolean', 'Whether the order is linked to a sales order (assemble-to-order).'));
                    Fields.Add(ContractMgt.ResponseField('orderStatus', 'string', 'The assembly order status, Open or Released. status holds the call result, so the order status is returned here.'));
                    Fields.Add(ContractMgt.ResponseField('status_', 'string', 'Same value as orderStatus. Kept for callers that already read status_.'));
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'Posting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('dueDate', 'string', 'Due date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('startingDate', 'string', 'Starting date in YYYY-MM-DD format.'));
                    Fields.Add(ContractMgt.ResponseField('endingDate', 'string', 'Ending date in YYYY-MM-DD format.'));
                    Field := ContractMgt.ResponseField('lines', 'object', 'Component line counts by line type.');
                    Field.Add('children', AssemblyLineCountChildren());
                    Fields.Add(Field);
                    Field := ContractMgt.ResponseField('costs', 'object', 'Expected and actual cost breakdown and the unit cost of the order.');
                    Field.Add('children', AssemblyCostChildren());
                    Fields.Add(Field);
                end;
        end;
        Response.Add('fields', Fields);
        if MessageType in ['Inventory.TransferOrder.Statistics', 'Inventory.TransferOrder.PreviewPost'] then
            AddUnknownKeyWarnings(Response);
    end;

    local procedure ItemChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Field: JsonObject;
    begin
        Children.Add(ContractMgt.ResponseField('itemNo', 'string', 'The Item No.'));
        Children.Add(ContractMgt.ResponseField('itemSystemId', 'string', 'The Item SystemId.'));
        Field := ContractMgt.ResponseField('attributes', 'array', 'The attributes of the item that passed the filters.');
        Field.Add('children', AttributeValueChildren());
        Children.Add(Field);
    end;

    local procedure AttributeValueChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('attributeId', 'integer', 'Numeric attribute id.'));
        Children.Add(ContractMgt.ResponseField('attributeName', 'string', 'Attribute name.'));
        Children.Add(ContractMgt.ResponseField('type', 'string', 'Option, Text, Integer, Decimal or Date.'));
        Children.Add(ContractMgt.ResponseField('unitOfMeasure', 'string', 'Unit of measure of the definition.'));
        Children.Add(ContractMgt.ResponseField('valueId', 'integer', 'Id of the assigned value; 0 when no value is assigned.'));
        Children.Add(ContractMgt.ResponseField('value', 'string', 'The assigned value as text, a date as YYYY-MM-DD; empty when none.'));
        Children.Add(ContractMgt.ResponseField('numericValue', 'decimal', 'The number for Integer and Decimal attributes with a value; empty text otherwise.'));
        Children.Add(ContractMgt.ResponseField('dateValue', 'string', 'The date in YYYY-MM-DD format for Date attributes with a value; empty text otherwise.'));
    end;

    local procedure MappingResultChildren(ForUpdate: Boolean) Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('attributeName', 'string', 'Attribute name.'));
        Children.Add(ContractMgt.ResponseField('attributeId', 'integer', 'Numeric attribute id.'));
        Children.Add(ContractMgt.ResponseField('valueId', 'integer', 'Id of the value now assigned.'));
        if ForUpdate then begin
            Children.Add(ContractMgt.ResponseField('before', 'string', 'The value before the change, a date as YYYY-MM-DD; empty when it could not be read.'));
            Children.Add(ContractMgt.ResponseField('after', 'string', 'The value after the change, a date as YYYY-MM-DD.'));
        end else begin
            Children.Add(ContractMgt.ResponseField('value', 'string', 'The value now assigned, a date as YYYY-MM-DD.'));
            Children.Add(ContractMgt.ResponseField('changed', 'boolean', 'False when the item already had this value.'));
            Children.Add(ContractMgt.ResponseField('before', 'string', 'The replaced value, a date as YYYY-MM-DD; only when overwrite replaced a different value.'));
        end;
    end;

    local procedure CreatedValueChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('valueId', 'integer', 'Id of the created option value.'));
        Children.Add(ContractMgt.ResponseField('value', 'string', 'The created option value.'));
    end;

    local procedure TransferLineResponseChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('lineNo', 'integer', 'Line number; the first line is 10000 and each next one adds 10000.'));
        Children.Add(ContractMgt.ResponseField('itemNo', 'string', 'Item number.'));
        Children.Add(ContractMgt.ResponseField('description', 'string', 'Line description.'));
        Children.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Quantity.'));
        Children.Add(ContractMgt.ResponseField('unitOfMeasureCode', 'string', 'Unit of measure code.'));
    end;

    local procedure QuantityTotalChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Sum of the line quantities.'));
    end;

    local procedure TransferPredictedChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('postedShipmentNo', 'string', 'Predicted shipment number; only for postingType Ship.'));
        Children.Add(ContractMgt.ResponseField('postedReceiptNo', 'string', 'Predicted receipt number; only for postingType Receive.'));
        Children.Add(ContractMgt.ResponseField('postedDirectTransferNo', 'string', 'Predicted direct transfer number; only for a direct transfer.'));
    end;

    local procedure AssemblyPredictedChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('postedAssemblyNo', 'string', 'Predicted posted assembly document number; empty when no assembly output entry was captured.'));
    end;

    local procedure PreviewTotalsChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('balanced', 'boolean', 'Whether the predicted G/L entries balance; only present when G/L entries were captured.'));
        Children.Add(ContractMgt.ResponseField('totalDebitLCY', 'decimal', 'Total predicted debit in local currency.'));
        Children.Add(ContractMgt.ResponseField('totalCreditLCY', 'decimal', 'Total predicted credit in local currency.'));
    end;

    local procedure PreviewTableChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('tableId', 'integer', 'Business Central table number of the captured entries.'));
        Children.Add(ContractMgt.ResponseField('tableName', 'string', 'Table name.'));
        Children.Add(ContractMgt.ResponseField('tableCaption', 'string', 'Table caption.'));
        Children.Add(ContractMgt.ResponseField('entryCount', 'integer', 'Number of captured entries in this table.'));
        Children.Add(ContractMgt.ResponseField('entries', 'array', 'The captured entries as field-value objects.'));
    end;

    local procedure TransferStatisticsChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('lineCount', 'integer', 'Number of top-level lines.'));
        Children.Add(ContractMgt.ResponseField('quantity', 'decimal', 'Sum of the line quantities.'));
        Children.Add(ContractMgt.ResponseField('parcels', 'decimal', 'Sum of quantity divided by units per parcel, rounded up per line.'));
        Children.Add(ContractMgt.ResponseField('netWeight', 'decimal', 'Sum of line quantity times net weight.'));
        Children.Add(ContractMgt.ResponseField('grossWeight', 'decimal', 'Sum of line quantity times gross weight.'));
        Children.Add(ContractMgt.ResponseField('volume', 'decimal', 'Sum of line quantity times unit volume.'));
    end;

    local procedure AssemblyLineCountChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('total', 'integer', 'All component lines.'));
        Children.Add(ContractMgt.ResponseField('item', 'integer', 'Lines of type Item.'));
        Children.Add(ContractMgt.ResponseField('resource', 'integer', 'Lines of type Resource.'));
        Children.Add(ContractMgt.ResponseField('text', 'integer', 'Text lines (type blank).'));
    end;

    local procedure AssemblyCostChildren() Children: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Children.Add(ContractMgt.ResponseField('totalExpectedCost', 'decimal', 'Sum of the expected cost of the component lines.'));
        Children.Add(ContractMgt.ResponseField('totalActualCost', 'decimal', 'Sum of the actual costs below.'));
        Children.Add(ContractMgt.ResponseField('actualMaterialCost', 'decimal', 'Actual material cost.'));
        Children.Add(ContractMgt.ResponseField('actualResourceCost', 'decimal', 'Actual resource cost.'));
        Children.Add(ContractMgt.ResponseField('actualCapacityCost', 'decimal', 'Actual capacity cost.'));
        Children.Add(ContractMgt.ResponseField('actualCapacityOverhead', 'decimal', 'Actual capacity overhead.'));
        Children.Add(ContractMgt.ResponseField('actualMfgOverhead', 'decimal', 'Actual manufacturing overhead.'));
        Children.Add(ContractMgt.ResponseField('unitCost', 'decimal', 'Unit cost of the order.'));
        Children.Add(ContractMgt.ResponseField('indirectCostPercent', 'decimal', 'Indirect cost percentage of the order.'));
        Children.Add(ContractMgt.ResponseField('overheadRate', 'decimal', 'Overhead rate of the order.'));
    end;

    /// <summary>Builds the errors chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetErrors(MessageType: Text) Errors: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        StagedLines: Codeunit "Staged Lines ori";
    begin
        if MessageType in ['Item.Attribute.Get', 'Inventory.Attribute.Get', 'Item.Attribute.Create', 'Inventory.Attribute.Create', 'Item.Attribute.Update', 'Inventory.Attribute.Update'] then
            AddLookupErrors(Errors, 'Item');
        if MessageType in ['Inventory.TransferOrder.Release', 'Inventory.TransferOrder.Reopen', 'Inventory.TransferOrder.Post', 'Inventory.TransferOrder.PreviewPost', 'Inventory.TransferOrder.Statistics'] then
            AddDocumentLookupErrors(Errors, 'Transfer Header', 'transferOrderNo', '', '', MessageType in ['Inventory.TransferOrder.Post', 'Inventory.TransferOrder.PreviewPost']);
        if MessageType in ['Inventory.AssemblyOrder.RefreshLines', 'Inventory.AssemblyOrder.Release', 'Inventory.AssemblyOrder.Reopen', 'Inventory.AssemblyOrder.Post', 'Inventory.AssemblyOrder.PreviewPost', 'Inventory.AssemblyOrder.Statistics'] then
            if MessageType in ['Inventory.AssemblyOrder.Post', 'Inventory.AssemblyOrder.PreviewPost'] then
                AddDocumentLookupErrors(Errors, 'Assembly Header', 'assemblyOrderNo', ' postingDate is not YYYY-MM-DD, or quantityToAssemble is not a number; nothing is posted.', ' Send postingDate as YYYY-MM-DD and quantityToAssemble as a JSON number.', false)
            else
                AddDocumentLookupErrors(Errors, 'Assembly Header', 'assemblyOrderNo', '', '', false);
        if MessageType in ['Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create', 'Inventory.AssemblyOrder.Create', 'Inventory.TransferOrder.Create'] then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MultipleErrors, 'Several independent request values are invalid; no header or definition is inserted.', 'Correct every errors[] entry before retrying.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A supplied text, number, boolean, date or array has the wrong JSON format.', 'Use the named parameter, received value, expected format and nextStep.'));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'An item or location named in a create request does not exist.', 'Choose existing records and correct all reported values.'));
        end;
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No items found matching the specified criteria.', 'The Item range resolved to no records.', 'Send a subject, item identifier or tableView that matches an Item.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'includeUnassigned is not true or false.', 'Send true or false, or leave includeUnassigned out.'));
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create', 'Item.Attribute.Update', 'Inventory.Attribute.Update':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidLine, 'attributes is absent, empty, not an array, or contains an entry that is not an object.', 'Send at least one attribute object in data.attributes.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'An attribute object has no name or attributeId, or no value.', 'Send name or attributeId and value, numericValue or dateValue in each object.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The attribute, option value, or (for Update) item mapping does not exist.', 'Create the definition with Inventory.AttributeDefinition.Create; use createValueIfMissing for an option value, or Inventory.Attribute.Create for a missing mapping.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The requested type or value does not match the attribute type.', 'Send the actual type and a value of that type.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, 'attributeId and name identify different attributes.', 'Send one identifier or identifiers for the same attribute.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The item is blocked, or Create would replace a different value without overwrite.', 'Set allowBlocked only for an intentional write; set overwrite on the attribute or use Inventory.Attribute.Update.'));
                end;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'Attribute definition requires data.name.', 'Send a non-empty name.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'Attribute definition requires data.type.', 'Send Option, Text, Integer, Decimal or Date.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Unknown attribute type.', 'Use Option, Text, Integer, Decimal or Date.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Item attribute "%1" already exists.', 'The definition name is already used.', 'Use the existing definition or choose another name.'));
                end;
            'Inventory.TransferOrder.Create':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'transferFromCode must be specified in the request JSON.', 'Send the source location code.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'transferToCode must be specified in the request JSON.', 'Send the destination location code.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'inTransitCode must be specified when directTransfer is false.', 'Send inTransitCode, or set directTransfer to true.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'directTransfer is not a boolean, a date key is not YYYY-MM-DD, or lines is not an array.', 'Send true or false, dates as YYYY-MM-DD and lines as an array.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'receiptDate %1 does not fit shipmentDate %2. Business Central calculates receipt date %3 from this shipment date, the shipping time, the warehouse handling times and the calendars.', 'shipmentDate and receiptDate are both sent, and Business Central cannot keep both. Nothing is created.', 'Send only one of the two dates, or a pair that fits; expected holds the receipt date for the requested shipmentDate.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidLine, 'One or more transfer lines are invalid.', 'Correct the reported line fields and retry.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::LimitExceeded, 'A request can contain at most 200 lines.', 'Send no more than 200 lines, or send them as a staged file with stagingId.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Field %1 is restricted for write. Cannot use value ''%2''.', 'A field-level write restriction blocks the requested value.', 'Remove the restricted field or grant the required permission.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own validation error text.', 'Transfer Header validation rejected a location, date or other value.', 'Read the error text and correct the request.'));
                    AddPermissionError(Errors, 'The caller cannot write Transfer Header records');
                    StagedLines.AddErrors(Errors);
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, '{jsonName} is required in every record.', 'ItemNo_ or Quantity is missing or blank in a staged record; parameter names stagingId[n].fields.<jsonName>.', 'Send the value in every record. A Quantity of 0 is allowed.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'Item "{no}" was not found.', 'The item, or the VariantCode or UnitofMeasureCode for that item, of a staged record does not exist.', 'Send values that exist. Nothing was created and the staged file was kept.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Item "{no}" is blocked.', 'The item of a staged record is blocked.', 'Unblock the item, or send another one. Nothing was created and the staged file was kept.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Record {n} sends {jsonName}. A transfer line takes this value from the header of the order, never from the record.', 'A staged record sends a copy of a header value, also when it equals the header; the notes list the fields.', 'Remove the field from the record. The parameters of the request set the header.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Record {n} sends {jsonName}. Business Central fills in this field itself, by posting or by calculation.', 'A staged record sends a field that Business Central maintains; the notes list the fields.', 'Remove the field from the record.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'output staged needs lines or stagingId. This request has no lines to stage.', 'output is staged and the request has no lines.', 'Send the lines in lines or in a staged file, or leave output out.'));
                end;
            'Inventory.TransferOrder.Release':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Transfer order %1 has no line with a quantity to release.', 'The order is Open and has no line with a quantity.', 'Add a line with an item and a quantity to the transfer order, then release it again.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own release error text.', 'Business Central refused to release the order.', 'Read the error text and correct the order.'));
                    AddPermissionError(Errors, 'The caller cannot write Transfer Header records');
                end;
            'Inventory.TransferOrder.Reopen':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own reopen error text.', 'Business Central refused to reopen the order.', 'Read the error text and correct the order.'));
                    AddPermissionError(Errors, 'The caller cannot write Transfer Header records');
                end;
            'Inventory.TransferOrder.Post':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'postingType must be "Ship" or "Receive". "ShipReceive" is not accepted on a non-direct transfer. Received: %1', 'postingType is not Ship or Receive (ShipReceive is refused too).', 'Send Ship or Receive in two separate calls.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own posting error text.', 'Business Central refused the posting, for example because the order is not ready to ship or receive.', 'Read the error text and correct the order or setup.'));
                    AddPermissionError(Errors, 'The caller lacks Inv. Posting Gate, which posting requires in addition to the Bifrost "Full Access" permission set');
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::NothingToPreview, 'The preview produced no entries. Nothing would be posted.', 'Add a line quantity to ship or receive and retry.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::NothingToPreview, 'Transfer order %1 has no lines to post.', 'The order has no lines.', 'Create the lines first and retry.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'postingType must be "Ship" or "Receive". Received: %1', 'postingType is neither Ship nor Receive.', 'Send Ship or Receive.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own posting error text.', 'The transfer posting preview failed.', 'Read the error text and correct the order or setup.'));
                    AddPermissionError(Errors, 'The caller cannot read Transfer Header records');
                end;
            'Inventory.TransferOrder.Statistics':
                AddPermissionError(Errors, 'The caller cannot read Transfer Header records');
            'Inventory.AssemblyOrder.Create':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'A supplied quantity is zero or negative.', 'Send a quantity greater than zero.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'quantityToAssemble is higher than quantity.', 'Send a quantityToAssemble that is not higher than quantity, or leave it out.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The item does not have the variantCode or unitOfMeasureCode, or binCode does not exist at the location of the order. Without locationCode the default location for orders in Assembly Setup is used.', 'Send values that exist for the item and the location, or leave them out.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'itemNo must be specified in the request JSON.', 'Send the parent item number.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'quantity must be specified and greater than 0 in the request JSON.', 'Send a positive quantity.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'quantity or quantityToAssemble is not a number, refreshLines is not a boolean, or a date key is not YYYY-MM-DD.', 'Send numbers as JSON numbers, true or false for refreshLines and dates as YYYY-MM-DD.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Field %1 is restricted for write. Cannot use value ''%2''.', 'A field-level write restriction blocks the requested value.', 'Remove the restricted field or grant the required permission.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own validation error text.', 'Assembly Header validation rejected the request.', 'Read the error text and correct the item, location, dates or quantity.'));
                    AddPermissionError(Errors, 'The caller cannot write Assembly Header records');
                end;
            'Inventory.AssemblyOrder.RefreshLines':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'The order is released.', 'Reopen the order with Inventory.AssemblyOrder.Reopen, then refresh the lines.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own validation error text.', 'The order is an assemble-to-order order linked to a sales line, the parent item is blocked, or Business Central refused to rebuild the component lines.', 'Read the error text and correct the order.'));
                    AddPermissionError(Errors, 'The caller cannot write Assembly Header records');
                end;
            'Inventory.AssemblyOrder.Release':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own release error text.', 'Business Central refused to release the order.', 'Read the error text and correct the order.'));
                    AddPermissionError(Errors, 'The caller cannot write Assembly Header records');
                end;
            'Inventory.AssemblyOrder.Reopen':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own reopen error text.', 'Business Central refused to reopen the order.', 'Read the error text and correct the order.'));
                    AddPermissionError(Errors, 'The caller cannot write Assembly Header records');
                end;
            'Inventory.AssemblyOrder.Post':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'quantityToAssemble is 0 or below. The order is unchanged.', 'Leave quantityToAssemble out to use the quantity saved on the order, or send a value greater than zero.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'quantityToAssemble is higher than the remaining quantity of the order. The order is unchanged.', 'Send a quantityToAssemble that is not higher than the remaining quantity, or leave it out.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own posting error text.', 'Business Central refused the posting, for example because the components are not available or the posting date is not allowed. The order is unchanged.', 'Read the error text and correct the order or setup.'));
                    AddPermissionError(Errors, 'The caller lacks Inv. Posting Gate, which posting requires in addition to the Bifrost "Full Access" permission set');
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'quantityToAssemble is 0 or below.', 'Leave quantityToAssemble out to use the quantity saved on the order, or send a value greater than zero.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'quantityToAssemble is higher than the remaining quantity of the order.', 'Send a quantityToAssemble that is not higher than the remaining quantity, or leave it out.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::NothingToPreview, 'The preview produced no entries. Nothing would be posted.', 'Add a quantity to assemble and retry.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::NothingToPreview, 'Assembly order %1 has no lines to post.', 'The order has no component lines.', 'Refresh the lines with Inventory.AssemblyOrder.RefreshLines and retry.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'Business Central''s own posting error text.', 'The assembly posting preview failed.', 'Read the error text and correct the order or setup.'));
                    AddPermissionError(Errors, 'The caller cannot read Assembly Header records');
                end;
            'Inventory.AssemblyOrder.Statistics':
                AddPermissionError(Errors, 'The caller cannot read Assembly Header records');
        end;
        if MessageType in ['Inventory.TransferOrder.Statistics', 'Inventory.TransferOrder.PreviewPost'] then
            AddUnknownKeyError(Errors, '');
        if MessageType in ['Item.Attribute.Create', 'Inventory.Attribute.Create', 'Item.Attribute.Update', 'Inventory.Attribute.Update', 'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create',
            'Inventory.TransferOrder.Create', 'Inventory.TransferOrder.Release', 'Inventory.TransferOrder.Reopen', 'Inventory.TransferOrder.Post',
            'Inventory.AssemblyOrder.Create', 'Inventory.AssemblyOrder.RefreshLines', 'Inventory.AssemblyOrder.Release', 'Inventory.AssemblyOrder.Reopen', 'Inventory.AssemblyOrder.Post']
        then
            AddUnknownParameterError(Errors);
    end;

    /// <summary>Adds the refusal that Bifrost Foundation returns to a type that is not read only when a request has an undeclared key.</summary>
    procedure AddUnknownParameterError(var Errors: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        UnknownParameterWhenLbl: Label 'The request has a key that the type does not declare. Nothing is executed.', Locked = true;
        UnknownParameterFixLbl: Label 'Remove the key or correct its name.', Locked = true;
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownParameterWhenLbl, UnknownParameterFixLbl));
    end;

    local procedure AddPermissionError(var Errors: JsonArray; PermissionReason: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied,
            'Permission denied for this inventory message type.',
            PermissionReason + '.', 'Assign the missing permission set to the caller.'));
    end;

    local procedure AddDocumentLookupErrors(var Errors: JsonArray; RecordName: Text; DocumentAlias: Text; ExtraWhen: Text; ExtraNextStep: Text; NeedsPostingType: Boolean)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MissingWhen: Text;
        MissingNextStep: Text;
    begin
        MissingWhen := 'No ' + RecordName + ' identifier in subject or data.';
        MissingNextStep := 'Send subject or an identifier key under data.';
        if NeedsPostingType then begin
            MissingWhen += ' A non-direct transfer order also requires postingType.';
            MissingNextStep += ' For a non-direct transfer, send postingType Ship or Receive.';
        end;
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, MissingWhen, MissingNextStep));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound,
            'An identifier was given but matches no ' + RecordName + '.', 'Check the value or look the record up first.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers,
            'Two identifiers were given that point to different records.', 'Send one identifier.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat,
            'data is not a JSON object (parameter data); an identifier key under data (documentNo, ' + DocumentAlias + ', no, systemId, recordSystemId, id) is not a JSON string (null, a number, a boolean, an object or an array); or a SystemId is not a GUID. parameter names the key.' + ExtraWhen,
            'Send data as a JSON object, each identifier as a JSON string and a SystemId as a GUID. Nothing is looked up while one is wrong.' + ExtraNextStep));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MultipleErrors,
            'More than one identifier key is of the wrong type; errors[] lists each, in the order the keys are read. Nothing is looked up while one is wrong.',
            'Fix every listed key and send the request again.'));
    end;

    local procedure AddLookupErrors(var Errors: JsonArray; RecordName: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter,
            'No ' + RecordName + ' identifier in subject or data.', 'Send subject or an identifier key under data.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound,
            'An identifier was given but matches no ' + RecordName + '.', 'Check the value or look the record up first.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers,
            'Two identifiers were given that point to different records.', 'Send one identifier.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat,
            'A SystemId or document identifier cannot be read.', 'Send a GUID for SystemId keys and text for document numbers.'));
    end;

    /// <summary>Builds the effect chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetEffect(MessageType: Text) Effect: JsonObject
    var
        Preconditions: JsonArray;
    begin
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    SetEffect(Effect, 'read', 'Reads Item attribute definitions and the values assigned to the resolved Items. Nothing is changed.', true, 'BIFROST Read ori');
                    Preconditions.Add('At least one Item matches the subject, identifiers or tableView.');
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                begin
                    SetEffect(Effect, 'write', 'Assigns attribute values to one Item. A missing value is created (an Option value only when createValueIfMissing is set) and an existing different value is replaced only when overwrite is set. The Item must not be blocked unless allowBlocked is set.', false, 'BIFROST Full ori');
                    Preconditions.Add('The Item exists and is not blocked, or allowBlocked is true.');
                    Preconditions.Add('Each attribute definition already exists; create it with Inventory.AttributeDefinition.Create.');
                end;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                begin
                    SetEffect(Effect, 'write', 'Replaces the value of attribute mappings the Item already has. A missing value is created (an Option value only when createValueIfMissing is set). The Item must not be blocked unless allowBlocked is set.', false, 'BIFROST Full ori');
                    Preconditions.Add('The Item exists and is not blocked, or allowBlocked is true.');
                    Preconditions.Add('The Item already has a mapping for each attribute; use Inventory.Attribute.Create for a new one.');
                end;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                begin
                    SetEffect(Effect, 'write', 'Creates one Item Attribute definition and, for type Option, the listed option values. No Item is changed.', false, 'BIFROST Full ori');
                    Preconditions.Add('No attribute definition with the same name exists.');
                end;
            'Inventory.TransferOrder.Create':
                begin
                    SetEffect(Effect, 'write', 'Creates a Transfer Header with a new number from the number series and, when lines or stagingId are sent, the Transfer Lines. A staged file sent as stagingId is deleted when the call succeeds. With output staged, a new staged file holds the created lines. Nothing is posted.', false, 'BIFROST Full ori');
                    Preconditions.Add('The locations and items sent exist.');
                end;
            'Inventory.TransferOrder.Release':
                begin
                    SetEffect(Effect, 'write', 'Changes the status of the Transfer Header from Open to Released. An order that is already Released is returned unchanged.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order exists, has at least one line with a quantity and passes the release checks of Business Central.');
                end;
            'Inventory.TransferOrder.Reopen':
                begin
                    SetEffect(Effect, 'write', 'Changes the status of the Transfer Header from Released to Open. An order that is already Open is returned unchanged.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order exists.');
                end;
            'Inventory.TransferOrder.Post':
                begin
                    SetEffect(Effect, 'irreversible', 'Posts the Transfer Order as a shipment, a receipt or a direct transfer: creates the posted transfer shipment, receipt or direct transfer document with its item ledger and value entries, and updates or deletes the order. The call commits and ignores Omit Commit; the posting cannot be rolled back afterwards.', false, 'BIFROST Full ori');
                    Preconditions.Add('The caller holds Inv. Posting Gate in addition to the Bifrost "Full Access" permission set.');
                    Preconditions.Add('The order has lines and is ready to be shipped or received.');
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    SetEffect(Effect, 'read', 'Simulates posting inside a transaction that is always rolled back. No document or entry is kept. The preview of a direct transfer that is posted as one document can use one number of a number series with the Sequence implementation.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order has at least one line.');
                end;
            'Inventory.TransferOrder.Statistics':
                begin
                    SetEffect(Effect, 'read', 'Reads the lines of the Transfer Order and sums quantity, parcels, weights and volume. Nothing is changed.', true, 'BIFROST Read ori');
                    Preconditions.Add('The order exists.');
                end;
            'Inventory.AssemblyOrder.Create':
                begin
                    SetEffect(Effect, 'write', 'Creates an Assembly Header with a new number from the number series and its component lines from the BOM of the parent item. Nothing is posted.', false, 'BIFROST Full ori');
                    Preconditions.Add('The parent item exists and has an assembly BOM.');
                end;
            'Inventory.AssemblyOrder.RefreshLines':
                begin
                    SetEffect(Effect, 'write', 'Deletes the component lines of an Open assembly order and inserts them again from the BOM of the parent item. The order header is not changed by the request.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order exists.');
                end;
            'Inventory.AssemblyOrder.Release':
                begin
                    SetEffect(Effect, 'write', 'Changes the status of the Assembly Header from Open to Released. An order that is already Released is returned unchanged.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order exists and passes the release checks of Business Central.');
                end;
            'Inventory.AssemblyOrder.Reopen':
                begin
                    SetEffect(Effect, 'write', 'Changes the status of the Assembly Header from Released to Open. An order that is already Open is returned unchanged.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order exists.');
                end;
            'Inventory.AssemblyOrder.Post':
                begin
                    SetEffect(Effect, 'irreversible', 'Posts the Assembly Order: creates the posted assembly order with the item ledger and value entries for consumption and output. quantityToAssemble and postingDate, when sent, are written to the order together with the posting. A refused or failed call changes nothing. A successful call commits and ignores Omit Commit; the posting cannot be rolled back afterwards.', false, 'BIFROST Full ori');
                    AddCountUnit(CountUnitAssemblyOrder(), Effect);
                    Preconditions.Add('The caller holds Inv. Posting Gate in addition to the Bifrost "Full Access" permission set.');
                    Preconditions.Add('The components are available and the order has a quantity to assemble.');
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                begin
                    SetEffect(Effect, 'read', 'Simulates posting inside a transaction that is always rolled back. Nothing is written, including posted document numbers.', true, 'BIFROST Full ori');
                    Preconditions.Add('The order has at least one component line.');
                end;
            'Inventory.AssemblyOrder.Statistics':
                begin
                    SetEffect(Effect, 'read', 'Reads the Assembly Header, counts the component lines and sums the expected and actual cost. Nothing is changed.', true, 'BIFROST Read ori');
                    Preconditions.Add('The order exists.');
                end;
        end;
        Effect.Add('preconditions', Preconditions);
    end;

    /// <summary>Tests whether the deployed Foundation has the confirmation protocol (#192).</summary>
    /// <returns>True when Foundation defines the ConfirmationRequired error code. Older Foundation versions neither read nor document expectedCount.</returns>
    procedure SupportsConfirmation(): Boolean
    begin
        exit(Enum::"Bifrost Error Code ori".Names().Contains('ConfirmationRequired'));
    end;

    /// <summary>Adds the expectedCount parameter that names the count unit and the side-effect-free way to read it (#192).</summary>
    /// <param name="CountUnitText">What the count counts, from one of the CountUnit procedures.</param>
    /// <param name="Parameters">The parameters chapter to complete.</param>
    procedure AddExpectedCountParameter(CountUnitText: Text; var Parameters: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ExpectedCountKeyTok: Label 'expectedCount', Locked = true;
    begin
        if not SupportsConfirmation() then
            exit;
        Parameters.Add(ContractMgt.Parameter(ExpectedCountKeyTok, 'integer', false, CountUnitText + ' ' + CountReadText()));
    end;

    /// <summary>Appends the count unit sentence to the changes text of an irreversible effect chapter (#192).</summary>
    /// <param name="CountUnitText">What the count counts, from one of the CountUnit procedures.</param>
    /// <param name="Effect">The effect chapter to complete.</param>
    procedure AddCountUnit(CountUnitText: Text; var Effect: JsonObject)
    var
        Changes: JsonToken;
        ChangesText: Text;
    begin
        if not SupportsConfirmation() then
            exit;
        if Effect.Get('changes', Changes) then begin
            ChangesText := Changes.AsValue().AsText();
            Effect.Remove('changes');
        end;
        Effect.Add('changes', (ChangesText + ' ' + CountUnitText + ' ' + CountReadText()).Trim());
    end;

    /// <summary>Returns the shared sentence that says the count is 1 and how to read it without a side effect (#192).</summary>
    procedure CountReadText(): Text
    var
        ReadLbl: Label 'It is always 1. Always checked when sent; required only when Require Confirmation for Irreversible Messages is on in Bifrost Setup. To read the count without a side effect, send the same request without expectedCount: the call is refused with ConfirmationRequired and returns expected, and nothing is changed.', Comment = 'is-IS=Gildið er alltaf 1. Alltaf athugað þegar það er sent; krafist aðeins þegar Require Confirmation for Irreversible Messages er virkt í uppsetningu Bifröst. Til að lesa fjöldann án aukaverkana skaltu senda sömu beiðni án expectedCount: kallinu er hafnað með ConfirmationRequired og skilar expected, og engu er breytt.';
    begin
        exit(ReadLbl);
    end;

    /// <summary>Names what expectedCount counts for the Revaluation type (#192).</summary>
    procedure CountUnitRevaluation(): Text
    var
        UnitLbl: Label 'expectedCount counts the one revaluation journal batch this call posts, not its lines or the value entries it creates.', Comment = 'is-IS=expectedCount telur eina endurmatskeyrslu sem kallið bókar, ekki línur hennar eða virðisfærslurnar sem það býr til.';
    begin
        exit(UnitLbl);
    end;

    /// <summary>Names what expectedCount counts for the AssemblyOrder type (#192).</summary>
    procedure CountUnitAssemblyOrder(): Text
    var
        UnitLbl: Label 'expectedCount counts the one assembly order this call posts, not its component lines or the ledger entries it creates.', Comment = 'is-IS=expectedCount telur eina samsetningarpöntun sem kallið bókar, ekki efnislínur hennar eða birgðafærslurnar sem það býr til.';
    begin
        exit(UnitLbl);
    end;

    /// <summary>Names what expectedCount counts for the AdjustCost type (#192).</summary>
    procedure CountUnitAdjustCost(): Text
    var
        UnitLbl: Label 'For named request subjects with Require Confirmation for Irreversible Messages on, the following count and preview guidance applies: expectedCount counts the one cost adjustment run this call performs, not the items or entries the filters select.', Comment = 'is-IS=Fyrir beiðnir með nafngreindu subject þegar Require Confirmation for Irreversible Messages er virkt gilda eftirfarandi leiðbeiningar um fjölda og forskoðun: expectedCount telur eina kostnaðarleiðréttingarkeyrslu sem kallið framkvæmir, ekki vörurnar eða færslurnar sem síurnar velja.';
    begin
        exit(UnitLbl);
    end;

    /// <summary>Names what expectedCount counts for the CostToGL type (#192).</summary>
    procedure CountUnitCostToGL(): Text
    var
        UnitLbl: Label 'For named request subjects with Require Confirmation for Irreversible Messages on, the following count and preview guidance applies: expectedCount counts the one posting run this call performs, not the pending value entries it selects (postedValueEntryCount and remainingValueEntryCount in the response report those).', Comment = 'is-IS=Fyrir beiðnir með nafngreindu subject þegar Require Confirmation for Irreversible Messages er virkt gilda eftirfarandi leiðbeiningar um fjölda og forskoðun: expectedCount telur eina bókunarkeyrslu sem kallið framkvæmir, ekki biðfærslurnar sem það velur (postedValueEntryCount og remainingValueEntryCount í svarinu segja til um þær).';
    begin
        exit(UnitLbl);
    end;

    local procedure SetEffect(var Effect: JsonObject; EffectKind: Text; Changes: Text; Idempotent: Boolean; PermissionSetName: Text)
    begin
        Effect.Add('effect', EffectKind);
        Effect.Add('changes', Changes);
        Effect.Add('idempotent', Idempotent);
        Effect.Add('permissionSet', PermissionSetName);
    end;

    /// <summary>Builds the related chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetRelated(MessageType: Text) Related: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Create', 'Assign a missing attribute value.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Update', 'Replace an existing attribute mapping.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AttributeDefinition.Create', 'Create a new attribute definition.'));
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Update', 'Change an existing mapping instead of creating it.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Get', 'Read assigned and unassigned values.'));
                end;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Create', 'Create a mapping that does not exist.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Get', 'Read the current mapping first.'));
                end;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Get', 'Read definitions and values.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.Attribute.Create', 'Assign the new definition to an item.'));
                end;
            'Inventory.TransferOrder.Create':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Release', 'Release the order after its lines are ready.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Statistics', 'Inspect line totals.'));
                    Related.Add(ContractMgt.RelatedEntry('Data.Content.Convert', 'Stage the JSON text of the records (text, output staged) to get a stagingId.'));
                end;
            'Inventory.TransferOrder.Release':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Reopen', 'Reopen the order for editing.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Post', 'Post the released order.'));
                end;
            'Inventory.TransferOrder.Reopen':
                Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Release', 'Release the order again after editing.'));
            'Inventory.TransferOrder.Post':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.PreviewPost', 'Preview the posting without committing.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Release', 'Release before posting.'));
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Post', 'Actually post after the preview is correct.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Statistics', 'Inspect quantities before previewing.'));
                end;
            'Inventory.TransferOrder.Statistics':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.PreviewPost', 'Preview predicted entries.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.TransferOrder.Post', 'Ship or receive the order.'));
                end;
            'Inventory.AssemblyOrder.Create':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.RefreshLines', 'Refresh components from the BOM.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Release', 'Release the order after preparation.'));
                end;
            'Inventory.AssemblyOrder.RefreshLines':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Create', 'Create a new assembly order.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Statistics', 'Inspect the line counts and costs after the refresh.'));
                end;
            'Inventory.AssemblyOrder.Release':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Reopen', 'Reopen the order for editing.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Post', 'Post the released order.'));
                end;
            'Inventory.AssemblyOrder.Reopen':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Release', 'Release the order again after editing.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.RefreshLines', 'Rebuild the component lines after changing the order.'));
                end;
            'Inventory.AssemblyOrder.Post':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.PreviewPost', 'Preview the posting without committing.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Release', 'Release the order first when your process posts only released orders.'));
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Post', 'Actually post after the preview is correct.'));
            'Inventory.AssemblyOrder.Statistics':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.PreviewPost', 'Preview predicted entries.'));
                    Related.Add(ContractMgt.RelatedEntry('Inventory.AssemblyOrder.Post', 'Post the order.'));
                end;
        end;
    end;

    /// <summary>Builds the workflow chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetWorkflow(MessageType: Text) Workflow: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        case MessageType of
            'Inventory.TransferOrder.Create':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Create', 'Create the transfer header and optional lines.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Release', 'Release the completed order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Ship or receive the transfer.'));
                end;
            'Inventory.TransferOrder.Release':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Create', 'Create the order and its lines.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Release', 'Release the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Ship or receive the released order.'));
                end;
            'Inventory.TransferOrder.Reopen':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Reopen', 'Reopen the released order so it can be edited.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Release', 'Release the order again when the edits are done.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Ship or receive the order.'));
                end;
            'Inventory.TransferOrder.Post':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Statistics', 'Check quantities and totals.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Post with postingType Ship, then again with Receive.'));
                end;
            'Inventory.TransferOrder.PreviewPost':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Statistics', 'Check quantities and totals.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Post after the preview is acceptable.'));
                end;
            'Inventory.TransferOrder.Statistics':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Statistics', 'Read the totals of the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.TransferOrder.Post', 'Post after the preview is acceptable.'));
                end;
            'Inventory.AssemblyOrder.Create':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Create', 'Create the assembly order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Release', 'Release the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Post', 'Post the assembly order.'));
                end;
            'Inventory.AssemblyOrder.RefreshLines':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Create', 'Create the assembly order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.RefreshLines', 'Rebuild the component lines after the BOM changed.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Release', 'Release the order.'));
                end;
            'Inventory.AssemblyOrder.Release':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Create', 'Create the assembly order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Release', 'Release the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Post', 'Post the released order.'));
                end;
            'Inventory.AssemblyOrder.Reopen':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Reopen', 'Reopen the released order so it can be edited.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.RefreshLines', 'Rebuild the component lines.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Release', 'Release the order again.'));
                end;
            'Inventory.AssemblyOrder.Post':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Statistics', 'Inspect the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Post', 'Post the assembly order.'));
                end;
            'Inventory.AssemblyOrder.PreviewPost':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Statistics', 'Inspect the assembly order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Post', 'Post after the preview is acceptable.'));
                end;
            'Inventory.AssemblyOrder.Statistics':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Statistics', 'Read the line counts and costs of the order.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.PreviewPost', 'Preview the posting.'));
                    Steps.Add(ContractMgt.WorkflowStep('Inventory.AssemblyOrder.Post', 'Post after the preview is acceptable.'));
                end;
            else
                exit;
        end;
        Workflow.Add('steps', Steps);
    end;

    /// <summary>Builds the examples chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetExamples(MessageType: Text) Examples: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ParameterExample1Lbl: Label 'Read named attributes; replace the item and attribute names with your own', Comment = 'is-IS=Lesa nafngreindar eigindir; notaðu eigin vöru- og eigindaheiti';
        ParameterExample2Lbl: Label 'Read attributes by ID; replace the item and attribute IDs with your own', Comment = 'is-IS=Lesa eigindir eftir auðkenni; notaðu eigin vöru- og eigindaauðkenni';
    begin
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                begin
                    Examples.Add(ContractMgt.Example('Read item attributes', '{"type":"Inventory.Attribute.Get","subject":"1000","data":{"includeUnassigned":true}}', '{"status":"Success","items":[]}'));
                    Examples.Add(ContractMgt.Example(ParameterExample1Lbl, '{"type":"Inventory.Attribute.Get","subject":"1000","data":{"includeUnassigned":true,"attributeNames":["Colour"]}}', '{"status":"Success","items":[]}'));
                    Examples.Add(ContractMgt.Example(ParameterExample2Lbl, '{"type":"Inventory.Attribute.Get","subject":"1000","data":{"includeUnassigned":true,"attributeIds":[1]}}', '{"status":"Success","items":[]}'));
                end;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                Examples.Add(ContractMgt.Example('Assign an attribute', '{"type":"Inventory.Attribute.Create","subject":"1000","data":{"attributes":[{"name":"Finish","value":"Matte","overwrite":false,"createValueIfMissing":false}]}}', '{"status":"Success","itemNo":"1000","results":[{"attributeName":"Finish","value":"Matte","changed":true,"attributeId":2,"valueId":1}]}'));
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                Examples.Add(ContractMgt.Example('Update an attribute', '{"type":"Inventory.Attribute.Update","subject":"1000","data":{"attributes":[{"name":"Finish","value":"Gloss","createValueIfMissing":false}]}}', '{"status":"Success","itemNo":"1000","results":[{"attributeName":"Finish","before":"Matte","after":"Gloss","attributeId":2,"valueId":2}]}'));
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                Examples.Add(ContractMgt.Example('Create an option definition', '{"type":"Inventory.AttributeDefinition.Create","data":{"name":"Finish","type":"Option","optionValues":["Matte","Gloss"]}}', '{"status":"Success","attributeId":2,"attributeName":"Finish","type":"Option","createdValues":[{"valueId":1,"value":"Matte"},{"valueId":2,"value":"Gloss"}]}'));
            'Inventory.TransferOrder.Create':
                begin
                    Examples.Add(ContractMgt.Example('Create a transfer order', '{"type":"Inventory.TransferOrder.Create","data":{"transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true}}', '{"status":"Success","documentNo":"TO000456","statusAfter":"Open"}'));
                    Examples.Add(ContractMgt.Example('Create a transfer order from a staged file with [{"fields":{"ItemNo_":"XITEM","Quantity":"2","Description2":"Pallet 7"}}]; use the stagingId you got when you staged it', '{"type":"Inventory.TransferOrder.Create","data":{"transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true,"stagingId":"6f1c2b0e-3a5d-4c1e-9b7a-2d4e6f8a0b1c","output":"staged"}}', '{"status":"Success","documentNo":"TO000457","statusAfter":"Open","staged":true,"stagingId":"a1b2c3d4-0e5f-4a6b-8c7d-9e0f1a2b3c4d","noOfLines":1,"stagingConsumed":true,"totals":{"quantity":2}}'));
                end;
            'Inventory.TransferOrder.Release':
                Examples.Add(ContractMgt.Example('Release a transfer order', '{"type":"Inventory.TransferOrder.Release","data":{"documentNo":"TO000456"}}', '{"status":"Success","documentNo":"TO000456","transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true,"statusBefore":"Open","statusAfter":"Released"}'));
            'Inventory.TransferOrder.Reopen':
                Examples.Add(ContractMgt.Example('Reopen a transfer order', '{"type":"Inventory.TransferOrder.Reopen","data":{"documentNo":"TO000456"}}', '{"status":"Success","documentNo":"TO000456","transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true,"statusBefore":"Released","statusAfter":"Open"}'));
            'Inventory.TransferOrder.Post':
                Examples.Add(ContractMgt.Example('Ship a released transfer order', '{"type":"Inventory.TransferOrder.Post","data":{"expectedCount":1,"documentNo":"TO000456","postingType":"Ship"}}', '{"status":"Success","documentNo":"TO000456","postingType":"Ship","directTransfer":false,"postedShipmentNo":"109001","postedReceiptNo":"","orderDeleted":false,"postingDate":"2026-10-22"}'));
            'Inventory.TransferOrder.PreviewPost':
                Examples.Add(ContractMgt.Example('Preview shipping a transfer order', '{"type":"Inventory.TransferOrder.PreviewPost","data":{"documentNo":"TO000456","postingType":"Ship"}}', '{"status":"Success","entryCount":2,"glEntryCount":0,"rollback":true,"documentNo":"TO000456","postingType":"Ship","predictedNumbers":{"postedShipmentNo":"***"}}'));
            'Inventory.TransferOrder.Statistics':
                Examples.Add(ContractMgt.Example('Read transfer order totals', '{"type":"Inventory.TransferOrder.Statistics","data":{"documentNo":"TO000456"}}', '{"status":"Success","documentNo":"TO000456","directTransfer":false,"statusValue":"Released","totals":{"lineCount":1,"quantity":10,"parcels":0,"netWeight":0,"grossWeight":0,"volume":0}}'));
            'Inventory.AssemblyOrder.Create':
                Examples.Add(ContractMgt.Example('Create an assembly order', '{"type":"Inventory.AssemblyOrder.Create","data":{"itemNo":"1000","quantity":1}}', '{"status":"Success","documentNo":"AO000456","statusAfter":"Open","warnings":[]}'));
            'Inventory.AssemblyOrder.RefreshLines':
                Examples.Add(ContractMgt.Example('Refresh the component lines', '{"type":"Inventory.AssemblyOrder.RefreshLines","data":{"documentNo":"AO000456"}}', '{"status":"Success","documentNo":"AO000456","itemNo":"1000","quantity":1,"linesBefore":3,"linesAfter":3,"warnings":[]}'));
            'Inventory.AssemblyOrder.Release':
                Examples.Add(ContractMgt.Example('Release an assembly order', '{"type":"Inventory.AssemblyOrder.Release","data":{"documentNo":"AO000456"}}', '{"status":"Success","documentNo":"AO000456","itemNo":"1000","statusBefore":"Open","statusAfter":"Released"}'));
            'Inventory.AssemblyOrder.Reopen':
                Examples.Add(ContractMgt.Example('Reopen an assembly order', '{"type":"Inventory.AssemblyOrder.Reopen","data":{"documentNo":"AO000456"}}', '{"status":"Success","documentNo":"AO000456","itemNo":"1000","statusBefore":"Released","statusAfter":"Open"}'));
            'Inventory.AssemblyOrder.Post':
                Examples.Add(ContractMgt.Example('Post an assembly order', '{"type":"Inventory.AssemblyOrder.Post","data":{"expectedCount":1,"documentNo":"AO000456","postingDate":"2026-10-22"}}', '{"status":"Success","documentNo":"AO000456","postedDocumentNo":"32000001","itemNo":"1000","postingDate":"2026-10-22","assembleToOrder":false}'));
            'Inventory.AssemblyOrder.PreviewPost':
                Examples.Add(ContractMgt.Example('Preview posting an assembly order', '{"type":"Inventory.AssemblyOrder.PreviewPost","data":{"documentNo":"AO000456"}}', '{"status":"Success","entryCount":4,"glEntryCount":0,"rollback":true,"documentNo":"AO000456","itemNo":"1000","predictedNumbers":{"postedAssemblyNo":"***"}}'));
            'Inventory.AssemblyOrder.Statistics':
                Examples.Add(ContractMgt.Example('Read assembly order statistics', '{"type":"Inventory.AssemblyOrder.Statistics","data":{"documentNo":"AO000456"}}', '{"status":"Success","documentNo":"AO000456","itemNo":"1000","quantity":1,"orderStatus":"Open","status_":"Open","lines":{"total":3,"item":3,"resource":0,"text":0}}'));
        end;
    end;

    /// <summary>Builds the overview chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetOverview(MessageType: Text) Overview: Text
    begin
        case MessageType of
            'Item.Attribute.Get', 'Inventory.Attribute.Get':
                Overview := AttributeGetOverviewLbl;
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                Overview := AttributeCreateOverviewLbl;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                Overview := AttributeUpdateOverviewLbl;
            'Item.AttributeDefinition.Create', 'Inventory.AttributeDefinition.Create':
                Overview := AttributeDefinitionOverviewLbl;
            'Inventory.TransferOrder.Create':
                Overview := TransferCreateOverviewLbl;
            'Inventory.TransferOrder.Release':
                Overview := TransferReleaseOverviewLbl;
            'Inventory.TransferOrder.Reopen':
                Overview := TransferReopenOverviewLbl;
            'Inventory.TransferOrder.Post':
                Overview := TransferPostOverviewLbl;
            'Inventory.TransferOrder.PreviewPost':
                Overview := TransferPreviewOverviewLbl;
            'Inventory.TransferOrder.Statistics':
                Overview := TransferStatisticsOverviewLbl;
            'Inventory.AssemblyOrder.Create':
                Overview := AssemblyCreateOverviewLbl;
            'Inventory.AssemblyOrder.RefreshLines':
                Overview := AssemblyRefreshOverviewLbl;
            'Inventory.AssemblyOrder.Release':
                Overview := AssemblyReleaseOverviewLbl;
            'Inventory.AssemblyOrder.Reopen':
                Overview := AssemblyReopenOverviewLbl;
            'Inventory.AssemblyOrder.Post':
                Overview := AssemblyPostOverviewLbl;
            'Inventory.AssemblyOrder.PreviewPost':
                Overview := AssemblyPreviewOverviewLbl;
            'Inventory.AssemblyOrder.Statistics':
                Overview := AssemblyStatisticsOverviewLbl;
        end;
    end;

    /// <summary>Builds the notes chapter for matching Inventory and legacy Item helper selectors.</summary>
    procedure GetNotes(MessageType: Text) Notes: Text
    begin
        case MessageType of
            'Item.Attribute.Create', 'Inventory.Attribute.Create':
                Notes := AttributeCreateNotesLbl;
            'Item.Attribute.Update', 'Inventory.Attribute.Update':
                Notes := AttributeUpdateNotesLbl;
            'Inventory.TransferOrder.Create':
                Notes := TransferCreateNotesLbl + ' ' + TransferStagedNotes();
            'Inventory.TransferOrder.Release':
                Notes := 'Releases an Open transfer order. An order that is already Released is answered with Success and no change, with statusBefore and statusAfter both Released. An Open order without a line that has a quantity is refused as PreconditionFailed. Business Central''s own release checks apply and a failure is returned as its error text. The order is not posted; use Inventory.TransferOrder.Post to ship or receive it.';
            'Inventory.TransferOrder.Reopen':
                Notes := 'Reopens a Released transfer order. An order that is already Open is answered with Success and no change, with statusBefore and statusAfter both Open. Business Central''s own checks apply and a failure is returned as its error text. Use Inventory.TransferOrder.Release to release the order again.';
            'Inventory.TransferOrder.Post':
                Notes := TransferPostNotesLbl;
            'Inventory.TransferOrder.PreviewPost':
                Notes := TransferPreviewNotesLbl;
            'Inventory.TransferOrder.Statistics':
                Notes := 'Reads only, in any status. The totals cover the top-level lines of the order; lines derived from another line are not counted. parcels is each line''s quantity divided by its units per parcel, rounded up per line. netWeight, grossWeight and volume are the line quantity times the item''s net weight, gross weight and unit volume. The order status is returned in statusValue.';
            'Inventory.AssemblyOrder.Create':
                Notes := AssemblyCreateNotesLbl;
            'Inventory.AssemblyOrder.RefreshLines':
                Notes := 'The call takes no data key besides the order identifier. It rebuilds only the component lines from the current BOM of the parent item; manual changes to component lines are replaced. The header values of the order stay as they are, among them description, quantity, quantity to assemble, variant, unit of measure, location, bin, dates and dimensions. linesBefore and linesAfter are the line counts before and after. Repeating the call gives the same result.';
            'Inventory.AssemblyOrder.Release':
                Notes := 'Releases an Open assembly order. An order that is already Released is answered with Success and no change, with statusBefore and statusAfter both Released. Business Central''s own release checks apply and a failure is returned as its error text. The order is not posted; use Inventory.AssemblyOrder.Post.';
            'Inventory.AssemblyOrder.Reopen':
                Notes := 'Reopens a Released assembly order. An order that is already Open is answered with Success and no change, with statusBefore and statusAfter both Open. Business Central''s own checks apply and a failure is returned as its error text. Use Inventory.AssemblyOrder.Release to release the order again.';
            'Inventory.AssemblyOrder.Post':
                Notes := AssemblyPostNotesLbl;
            'Inventory.AssemblyOrder.PreviewPost':
                Notes := AssemblyPreviewNotesLbl;
            'Inventory.AssemblyOrder.Statistics':
                Notes := 'Reads only, in any status. lines counts the component lines by type. costs.totalExpectedCost sums the expected cost of the component lines and costs.totalActualCost the actual costs posted so far. The order status is returned in orderStatus, because status holds the call result. status_ repeats orderStatus for callers that already read it.';
        end;
    end;


    /// <summary>
    /// Adds the error entries of TryResolveItemNo to an errors chapter.
    /// </summary>
    /// <param name="Errors">The errors chapter to extend.</param>
    /// <param name="Required">True when the message type refuses a call with neither data.itemNo nor subject.</param>
    procedure AddItemNoSubjectErrors(var Errors: JsonArray; Required: Boolean)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ItemNoRequiredErr: Label 'itemNo is required.', Comment = 'is-IS=itemNo er nauðsynlegt.';
        ItemNoRequiredWhenTxt: Label 'Neither data.itemNo nor subject was sent.', Comment = 'is-IS=Hvorki data.itemNo né subject var sent.';
        ItemNoNextStepTxt: Label 'Send data.itemNo or the item number as subject.', Comment = 'is-IS=Sendu data.itemNo eða vörunúmerið sem subject.';
        ConflictErr: Label 'subject and itemNo name different items.', Comment = 'is-IS=subject og itemNo nefna ólíkar vörur.';
        ConflictWhenTxt: Label 'subject and data.itemNo were both sent and do not match.', Comment = 'is-IS=Bæði subject og data.itemNo voru send og þau passa ekki saman.';
        ConflictNextStepTxt: Label 'Send one item number, or make subject and data.itemNo the same.', Comment = 'is-IS=Sendu eitt vörunúmer, eða láttu subject og data.itemNo vera eins.';
        ItemNoFormatErr: Label 'itemNo must be a JSON value.', Comment = 'is-IS=itemNo verður að vera JSON-gildi.';
        ItemNoFormatWhenTxt: Label 'data.itemNo is an object or an array.', Comment = 'is-IS=data.itemNo er hlutur eða fylki.';
        ItemNoFormatNextStepTxt: Label 'Send the item number as text in data.itemNo.', Comment = 'is-IS=Sendu vörunúmerið sem texta í data.itemNo.';
    begin
        if Required then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ItemNoRequiredErr, ItemNoRequiredWhenTxt, ItemNoNextStepTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConflictingIdentifiers, ConflictErr, ConflictWhenTxt, ConflictNextStepTxt));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ItemNoFormatErr, ItemNoFormatWhenTxt, ItemNoFormatNextStepTxt));
    end;

    /// <summary>
    /// True when the request names an item selection: the subject, or data.itemNo, an Item SystemId key or data.tableView.
    /// A key that is absent, null or an empty string is not sent, and neither is a blank itemNo (#335).
    /// </summary>
    /// <param name="Argument">The message argument whose Subject is read.</param>
    /// <param name="Request">The data object.</param>
    /// <returns>True when something that selects items was sent.</returns>
    procedure HasItemSelection(var Argument: Record "Message Argument ori"; Request: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        if DelChr(Argument.Subject, '<>', ' ') <> '' then
            exit(true);
        if HasSelectionKey(Request) then
            exit(true);
        if not IsSent(Request, 'itemNo') then
            exit(false);
        Request.Get('itemNo', Token);
        if not Token.IsValue() then
            exit(true);
        exit(DelChr(Token.AsValue().AsText(), '<>', ' ') <> '');
    end;

    /// <summary>True when an Item SystemId key or data.tableView was sent, so Foundation's item lookup selects.</summary>
    /// <param name="Request">The data object.</param>
    /// <returns>True when one of those keys was sent.</returns>
    procedure HasSelectionKey(Request: JsonObject): Boolean
    var
        KeyName: Text;
    begin
        foreach KeyName in ItemIdKeys() do
            if IsSent(Request, KeyName) then
                exit(true);
        exit(IsSent(Request, 'tableView'));
    end;

    /// <summary>
    /// Refuses a malformed Item SystemId key before Foundation's item lookup, which skips it and would then select
    /// every item (#335). A malformed key is accepted when another selection in the request is valid, because that
    /// selection is the one the lookup uses.
    /// </summary>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="Request">The data object.</param>
    /// <param name="Collect">True to add the refusal to the collected errors instead of answering at once.</param>
    /// <returns>False when the call is refused.</returns>
    procedure CheckItemKeys(var Argument: Record "Message Argument ori"; Request: JsonObject; Collect: Boolean): Boolean
    var
        Token: JsonToken;
        KeyName: Text;
        BadKey: Text;
        Received: Text;
        KeyErr: Label '%1 must be the SystemId (GUID) of an item.', Comment = '%1 = request key; is-IS=%1 verður að vera SystemId (GUID) vöru.';
        KeyExpectedLbl: Label 'the SystemId (GUID) of an item', Comment = 'is-IS=SystemId (GUID) vöru';
        KeyNextStepLbl: Label 'Send the SystemId of the item in data.%1, or send an item number as data.itemNo.', Comment = '%1 = request key; is-IS=Sendu SystemId vörunnar í data.%1, eða sendu vörunúmer sem data.itemNo.';
    begin
        foreach KeyName in ItemIdKeys() do
            if IsSent(Request, KeyName) then
                if IsItemIdValue(Request, KeyName) then
                    exit(true)
                else
                    if BadKey = '' then
                        BadKey := KeyName;
        if BadKey = '' then
            exit(true);
        if DelChr(Argument.Subject, '<>', ' ') <> '' then
            exit(true);
        if IsTextValue(Request, 'itemNo') or IsTextValue(Request, 'tableView') then
            exit(true);
        Request.Get(BadKey, Token);
        Token.WriteTo(Received);
        if Collect then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(KeyErr, BadKey), BadKey, Received, KeyExpectedLbl, StrSubstNo(KeyNextStepLbl, BadKey))
        else
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(KeyErr, BadKey), BadKey, Received, KeyExpectedLbl, StrSubstNo(KeyNextStepLbl, BadKey));
        exit(false);
    end;

    local procedure ItemIdKeys() Keys: List of [Text]
    begin
        Keys.Add('itemId');
        Keys.Add('id');
        Keys.Add('systemId');
        Keys.Add('recordSystemId');
    end;

    /// <summary>True when the key has a value; null and an empty text count as not sent.</summary>
    /// <param name="Request">The data object.</param>
    /// <param name="KeyName">The request key.</param>
    /// <returns>True when a value was sent.</returns>
    procedure IsSent(Request: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not Request.Get(KeyName, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(true);
        if Token.AsValue().IsNull() then
            exit(false);
        exit(Token.AsValue().AsText() <> '');
    end;

    /// <summary>Returns a sent value as the received text of a refusal: the text itself, or the JSON of any other value.</summary>
    /// <param name="Token">The value the caller sent.</param>
    /// <returns>The text for received.</returns>
    procedure ReceivedText(Token: JsonToken) Received: Text
    begin
        Token.WriteTo(Received);
        if Received.StartsWith('"') then
            Received := Token.AsValue().AsText();
    end;

    /// <summary>A non-blank value that is not an object or an array. An item number may be sent as a JSON number.</summary>
    local procedure IsTextValue(Request: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not IsSent(Request, KeyName) then
            exit(false);
        Request.Get(KeyName, Token);
        if not Token.IsValue() then
            exit(false);
        exit(DelChr(Token.AsValue().AsText(), '<>', ' ') <> '');
    end;

    local procedure IsItemIdValue(Request: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
        SystemId: Guid;
    begin
        Request.Get(KeyName, Token);
        if not Token.IsValue() then
            exit(false);
        if not Evaluate(SystemId, Token.AsValue().AsText()) then
            exit(false);
        exit(not IsNullGuid(SystemId));
    end;

    /// <summary>
    /// Resolves one item number from data.itemNo and the message subject.
    /// The subject is the item number when itemNo is omitted. Different values are refused.
    /// </summary>
    /// <param name="Argument">The message argument. An error response is set when resolution fails.</param>
    /// <param name="RequestJson">The data object.</param>
    /// <param name="Required">True when a call with neither value must be MissingParameter.</param>
    /// <param name="ItemNo">The resolved item number, or blank when the call does not require one.</param>
    /// <returns>False when the response is already an error.</returns>
    procedure TryResolveItemNo(var Argument: Record "Message Argument ori"; RequestJson: JsonObject; Required: Boolean; var ItemNo: Code[20]): Boolean
    var
        Token: JsonToken;
        DataItemNo: Code[20];
        SubjectItemNo: Code[20];
        ReceivedItemNo: Text;
        ItemNoRequiredErr: Label 'itemNo is required.', Comment = 'is-IS=itemNo er nauðsynlegt.';
        ItemNoExpectedTxt: Label 'A non-empty item number in data.itemNo or subject.', Comment = 'is-IS=Ótómt vörunúmer í data.itemNo eða subject.';
        ItemNoNextStepTxt: Label 'Send data.itemNo or the item number as subject.', Comment = 'is-IS=Sendu data.itemNo eða vörunúmerið sem subject.';
        ItemNoFormatErr: Label 'itemNo must be a JSON string or number.', Comment = 'is-IS=itemNo verður að vera JSON-strengur eða tala.';
        ItemNoFormatExpectedTxt: Label 'A JSON string or number.', Comment = 'is-IS=JSON-strengur eða tala.';
        ItemNoFormatNextStepTxt: Label 'Send the item number as text in data.itemNo.', Comment = 'is-IS=Sendu vörunúmerið sem texta í data.itemNo.';
        ConflictErr: Label 'subject %1 and itemNo %2 name different items.', Comment = '%1 = subject, %2 = item no.||is-IS=subject %1 og itemNo %2 nefna ólíkar vörur.';
        ConflictExpectedTxt: Label 'The same item number in subject and data.itemNo, or only one of them.', Comment = 'is-IS=Sama vörunúmer í subject og data.itemNo, eða aðeins annað.';
        ConflictNextStepTxt: Label 'Send one item number, or make subject and data.itemNo the same.', Comment = 'is-IS=Sendu eitt vörunúmer, eða láttu subject og data.itemNo vera eins.';
    begin
        Clear(ItemNo);
        ReceivedItemNo := '<missing>';
        if RequestJson.Get('itemNo', Token) then begin
            Token.WriteTo(ReceivedItemNo);
            if not Token.IsValue() then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, ItemNoFormatErr, 'itemNo', ReceivedItemNo, ItemNoFormatExpectedTxt, ItemNoFormatNextStepTxt);
                exit(false);
            end;
            if ReceivedItemNo in ['true', 'false'] then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, ItemNoFormatErr, 'itemNo', ReceivedItemNo, ItemNoFormatExpectedTxt, ItemNoFormatNextStepTxt);
                exit(false);
            end;
            if not Token.AsValue().IsNull() then
                DataItemNo := CopyStr(DelChr(Token.AsValue().AsText(), '<>', ' '), 1, MaxStrLen(DataItemNo));
        end;
        SubjectItemNo := CopyStr(DelChr(Argument.Subject, '<>', ' '), 1, MaxStrLen(SubjectItemNo));
        if (DataItemNo <> '') and (SubjectItemNo <> '') and (DataItemNo <> SubjectItemNo) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::ConflictingIdentifiers, StrSubstNo(ConflictErr, SubjectItemNo, DataItemNo), 'itemNo', DataItemNo, ConflictExpectedTxt, ConflictNextStepTxt);
            exit(false);
        end;
        if DataItemNo <> '' then
            ItemNo := DataItemNo
        else
            ItemNo := SubjectItemNo;
        if ItemNo <> '' then
            exit(true);
        if not Required then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, ItemNoRequiredErr, 'itemNo', ReceivedItemNo, ItemNoExpectedTxt, ItemNoNextStepTxt);
        exit(false);
    end;

    /// <summary>
    /// Reads the required number of a posted document. Absent, null or blank answers MissingParameter; an array, an
    /// object or a Boolean answers InvalidParameterFormat. A JSON number is read as text.
    /// </summary>
    /// <param name="Request">The data object.</param>
    /// <param name="Name">The request key.</param>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="MissingText">The error text when no value is sent.</param>
    /// <param name="Expected">What the refusal reports as expected.</param>
    /// <param name="NextStep">The next step of both refusals.</param>
    /// <param name="DocumentNo">The value as it was sent, before it is cut to the length of a document number.</param>
    /// <returns>False when the call is refused.</returns>
    procedure TryReadDocumentNo(Request: JsonObject; Name: Text; var Argument: Record "Message Argument ori"; MissingText: Text; Expected: Text; NextStep: Text; var DocumentNo: Text): Boolean
    var
        Token: JsonToken;
        Received: Text;
        FormatErr: Label '%1 must be text.', Comment = '%1 = parameter name; is-IS=%1 verður að vera texti.';
    begin
        DocumentNo := '';
        Received := '<missing>';
        if Request.Get(Name, Token) then begin
            Token.WriteTo(Received);
            if not Token.IsValue() or (Received in ['true', 'false']) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, Name), Name, Received, Expected, NextStep);
                exit(false);
            end;
            if not Token.AsValue().IsNull() then
                DocumentNo := Token.AsValue().AsText();
        end;
        if DelChr(DocumentNo, '<>', ' ') <> '' then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, MissingText, Name, Received, Expected, NextStep);
        exit(false);
    end;

    /// <summary>Reads a bounded JSON string and collects every invalid value before the caller writes.</summary>
    procedure ReadRequestText(Request: JsonObject; Name: Text; var Argument: Record "Message Argument ori"; Required: Boolean; MaximumLength: Integer): Text
    var
        Token: JsonToken;
        Serialized: Text;
        Value: Text;
        MissingErr: Label '%1 is required.', Comment = '%1 = parameter name; is-IS=%1 er nauðsynlegt.';
        FormatErr: Label '%1 must be text of at most %2 characters.', Comment = '%1 = parameter name, %2 = maximum length; is-IS=%1 verður að vera texti með að hámarki %2 stöfum.';
        ExpectedTxt: Label 'A JSON string of at most %1 characters.', Comment = '%1 = maximum length; is-IS=JSON-strengur með að hámarki %1 stöfum.';
        NextStepTxt: Label 'Send %1 as text in the documented format.', Comment = '%1 = parameter name; is-IS=Sendu %1 sem texta á skjalfestu sniði.';
    begin
        if not Request.Get(Name, Token) then begin
            if Required then
                Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, Name), Name, '<missing>', StrSubstNo(ExpectedTxt, MaximumLength), StrSubstNo(NextStepTxt, Name));
            exit('');
        end;
        Token.WriteTo(Serialized);
        if not Token.IsValue() or not Serialized.StartsWith('"') then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, Name, MaximumLength), Name, Serialized, StrSubstNo(ExpectedTxt, MaximumLength), StrSubstNo(NextStepTxt, Name));
            exit('');
        end;
        Value := Token.AsValue().AsText();
        if StrLen(Value) > MaximumLength then begin
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(FormatErr, Name, MaximumLength), Name, Value, StrSubstNo(ExpectedTxt, MaximumLength), StrSubstNo(NextStepTxt, Name));
            exit('');
        end;
        if Required and (Value = '') then
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, Name), Name, Serialized, StrSubstNo(ExpectedTxt, MaximumLength), StrSubstNo(NextStepTxt, Name));
        exit(Value);
    end;

    /// <summary>Adds actionable field context to the four scoped older-type domain refusals.</summary>
    procedure CompleteOlderDomainRefusal(var Argument: Record "Message Argument ori")
    var
        Response: JsonObject;
        Token: JsonToken;
        ParameterName: Text;
        PermissionNextLbl: Label 'Ask an administrator for the documented Inventory role and native table permissions, including Inv. Posting Gate for posting preview.', Comment = 'is-IS=Biddu stjórnanda um skjalfest birgðahlutverk og heimildir að stöðluðum töflum, þar á meðal Bókunarhlið birgða fyrir bókunarforskoðun.';
    begin
        Response := Argument.GetResponseJson();
        if not Response.Get('code', Token) then
            exit;
        ParameterName := 'domain';
        if Token.AsValue().AsText() = 'PermissionDenied' then begin
            ParameterName := 'permissionSet';
            if Response.Contains('nextStep') then
                Response.Replace('nextStep', PermissionNextLbl)
            else
                Response.Add('nextStep', PermissionNextLbl);
        end;
        if Response.Contains('parameter') then
            Response.Replace('parameter', ParameterName)
        else
            Response.Add('parameter', ParameterName);
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Reads a required item-application entry number without a platform conversion error.</summary>
    procedure TryReadEntryNo(Request: JsonObject; Name: Text; var Argument: Record "Message Argument ori"; var EntryNo: Integer): Boolean
    var
        Token: JsonToken;
        Serialized: Text;
        MissingErr: Label '%1 is required.', Comment = '%1 = parameter name; is-IS=%1 er nauðsynlegt.';
        FormatErr: Label '%1 must be a JSON integer.', Comment = '%1 = parameter name; is-IS=%1 verður að vera JSON-heiltala.';
        ExpectedLbl: Label 'a JSON integer identifying an existing entry', Comment = 'is-IS=JSON-heiltala sem auðkennir fyrirliggjandi færslu';
        NextLbl: Label 'Send %1 as a JSON integer from Inventory.ItemApplication.Get.', Comment = '%1 = parameter name; is-IS=Sendu %1 sem JSON-heiltölu úr Inventory.ItemApplication.Get.';
    begin
        if not Request.Get(Name, Token) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingErr, Name), Name, '', ExpectedLbl, StrSubstNo(NextLbl, Name));
            exit(false);
        end;
        Token.WriteTo(Serialized);
        if not Token.IsValue() or (DelChr(Serialized, '=', '-0123456789') <> '') or not Evaluate(EntryNo, Serialized, 9) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, Name), Name, Serialized, ExpectedLbl, StrSubstNo(NextLbl, Name));
            exit(false);
        end;
        exit(true);
    end;

    local procedure TransferStagedNotes(): Text
    var
        StagedLines: Codeunit "Staged Lines ori";
        StagedInput: Codeunit "Transfer Create Staged ori";
    begin
        exit(StrSubstNo(TransferStagedNotesLbl, JoinNames(StagedInput.GetHeaderFieldNames()), JoinNames(StagedInput.GetMaintainedFieldNames())) + ' ' + StagedLines.GetNotes());
    end;

    local procedure JoinNames(Names: List of [Text]) Joined: Text
    var
        Name: Text;
    begin
        foreach Name in Names do begin
            if Joined <> '' then
                Joined += ', ';
            Joined += Name;
        end;
    end;

    /// <summary>Responds once with every collected request problem; single errors retain their specific code.</summary>
    procedure RespondToProblems(var Argument: Record "Message Argument ori"): Boolean
    var
        ProblemsErr: Label 'Correct the reported request values before retrying.', Comment = 'is-IS=Leiðréttu tilgreind gildi beiðninnar áður en þú reynir aftur.';
    begin
        if not Argument.HasCollectedErrors() then
            exit(false);
        Argument.RespondWithCollectedErrors("Bifrost Error Code ori"::MultipleErrors, ProblemsErr);
        exit(true);
    end;

    /// <summary>Preserves a collected refusal and adds caller context only to an otherwise context-free native failure.</summary>
    procedure RespondWithNativeContext(var Argument: Record "Message Argument ori"; Parameter: Text; Received: Text; Expected: Text; NextStep: Text)
    var
        Response: JsonObject;
        Token: JsonToken;
    begin
        Argument.RespondWithLastError();
        Response := Argument.GetResponseJson();
        if not Response.Get('code', Token) then
            exit;
        if Token.AsValue().AsText() <> 'BusinessCentralError' then
            exit;
        AddMissingContext(Response, 'parameter', Parameter);
        AddMissingContext(Response, 'received', Received);
        AddMissingContext(Response, 'expected', Expected);
        AddMissingContext(Response, 'nextStep', NextStep);
        Argument.SetResponseJson(Response);
    end;

    local procedure AddMissingContext(var Response: JsonObject; Name: Text; Value: Text)
    var
        Token: JsonToken;
    begin
        if not Response.Get(Name, Token) then
            Response.Add(Name, Value)
        else
            if Token.AsValue().AsText() = '' then
                Response.Replace(Name, Value);
    end;

    /// <summary>
    /// Refuses the first data key, in request order, that is not in AllowedKeys, so that a misspelt key is not
    /// silently ignored (#355). Call it before any record is read or changed. Data that is not a JSON object is
    /// left to the format validation of the message type.
    /// </summary>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="AllowedKeys">The keys the type reads. The separator must be exactly comma and space.</param>
    /// <returns>False when the call is refused.</returns>
    procedure CheckUnknownKeys(var Argument: Record "Message Argument ori"; AllowedKeys: Text): Boolean
    var
        Request: JsonObject;
    begin
        if not TryReadRequest(Argument, Request) then
            exit(true);
        exit(CheckKeys(Argument, Request, '', AllowedKeys));
    end;

    /// <summary>
    /// Refuses the first unknown key inside the object parameter ObjectName; parameter names it as
    /// ObjectName.key. A value that is not an object is left to the reader of the parameter.
    /// </summary>
    /// <param name="Argument">The message argument; receives the refusal.</param>
    /// <param name="ObjectName">The name of the object parameter.</param>
    /// <param name="AllowedKeys">The keys read inside the object. The separator must be exactly comma and space.</param>
    /// <returns>False when the call is refused.</returns>
    procedure CheckUnknownObjectKeys(var Argument: Record "Message Argument ori"; ObjectName: Text; AllowedKeys: Text): Boolean
    var
        Request: JsonObject;
        Token: JsonToken;
    begin
        if not TryReadRequest(Argument, Request) then
            exit(true);
        if not Request.Get(ObjectName, Token) then
            exit(true);
        if not Token.IsObject() then
            exit(true);
        exit(CheckKeys(Argument, Token.AsObject(), ObjectName + '.', AllowedKeys));
    end;

    [TryFunction]
    local procedure TryReadRequest(var Argument: Record "Message Argument ori"; var Request: JsonObject)
    begin
        Request := Argument.GetRequestJson();
    end;

    local procedure CheckKeys(var Argument: Record "Message Argument ori"; Object: JsonObject; Prefix: Text; AllowedKeys: Text): Boolean
    var
        KeyName: Text;
    begin
        foreach KeyName in Object.Keys() do
            if not AllowedKeys.Split(', ').Contains(KeyName) then
                exit(RefuseUnknownKey(Argument, Prefix + KeyName, KeyName, AllowedKeys));
        exit(true);
    end;

    local procedure RefuseUnknownKey(var Argument: Record "Message Argument ori"; Parameter: Text; Received: Text; AllowedKeys: Text): Boolean
    var
        EmptyRequest: JsonObject;
        UnknownKeyErr: Label 'The request contains an unknown key: %1.', Comment = '%1 = request key; is-IS=Beiðnin inniheldur óþekktan lykil: %1.';
        UnknownKeyNextStepLbl: Label 'Remove or correct the key %1. Allowed keys: %2.', Comment = '%1 = request key, %2 = allowed keys; is-IS=Fjarlægðu eða leiðréttu lykilinn %1. Leyfðir lyklar: %2.';
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, StrSubstNo(UnknownKeyErr, Parameter), CopyStr(Parameter, 1, 250), CopyStr(Received, 1, 250), AllowedKeys, StrSubstNo(UnknownKeyNextStepLbl, Parameter, AllowedKeys));
        // Foundation warns after the handler that an undeclared key "may be ignored", which is untrue for a refused
        // request. It reads this working copy; the stored request is not changed.
        Argument.SetRequestJson(EmptyRequest);
        exit(false);
    end;

    /// <summary>Adds the errors chapter entry of a type that refuses unknown data keys.</summary>
    /// <param name="Errors">The errors chapter.</param>
    /// <param name="ExtraWhen">A sentence about keys inside an object parameter, or blank.</param>
    procedure AddUnknownKeyError(var Errors: JsonArray; ExtraWhen: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        UnknownWhenLbl: Label 'data contains a key this type does not read. Nothing is read or changed; parameter and received name the first such key and expected lists the allowed keys.', Locked = true;
        UnknownFixLbl: Label 'Remove or correct the key and send the request again.', Locked = true;
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWhenLbl + ExtraWhen, UnknownFixLbl));
    end;

    /// <summary>
    /// Describes warnings in the response chapter of a type that refuses unknown data keys, in place of
    /// Foundation's text for read types, which only warn.
    /// </summary>
    /// <param name="Response">The response chapter, with its fields array.</param>
    procedure AddUnknownKeyWarnings(var Response: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonToken;
        WarningsLbl: Label 'Optional warnings, each with code, message and, when they apply, parameter and nextStep. A data key outside the allowed keys is not warned about: the request is refused with UnknownParameter and nothing is executed.', Locked = true;
    begin
        Response.Get('fields', Fields);
        Fields.AsArray().Add(ContractMgt.ResponseField('warnings', 'array', WarningsLbl));
    end;
}
