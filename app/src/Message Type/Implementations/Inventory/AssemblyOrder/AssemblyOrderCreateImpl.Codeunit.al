namespace Origo.Bifrost.Inventory;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Location;
using Microsoft.Warehouse.Structure;
using Origo.Bifrost;

codeunit 10076854 "Assembly Order Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false));
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Assembly Header");
    end;

    procedure GetDescription() Description: Text[250]
    var
        DescriptionLbl: Label 'Creates a new assembly order header for a parent item, optionally refreshing component lines from the BOM.', Comment = 'is-IS=Býr til nýjan haus samsetningarpöntunar fyrir móðurvöru og getur endurnýjað íhlutalínur úr uppskrift. (setja saman, vörusett, smíða vöru, íhlutalisti, framleiða eftir pöntun, vöruknippi).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'assembly order, assemble, kit, build a product, bill of materials, bom, make to order, bundle', Comment = 'is-IS=samsetningarpöntun, setja saman, vörusett, smíða vöru, uppskrift, íhlutalisti, framleiða eftir pöntun, vöruknippi';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Creates a new assembly order for a parent item; use RefreshLines, Release or Post after creation.', Comment = 'is-IS=Býr til nýja samsetningarpöntun fyrir móðurvöru; notaðu RefreshLines, Release eða Post eftir stofnun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Envelope := Parts.GetEnvelope('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        // Foundation reads these paths for strict validation even when no target chapter is published.
        // Preserve the formerly accepted, ignored data keys without presenting an existing order as a selector (#336).
        Target.Add(ContractMgt.TargetEntry('data.documentNo, data.assemblyOrderNo, data.no', 'string', ''));
        Target.Add(ContractMgt.TargetEntry('data.systemId, data.recordSystemId', 'string', ''));
        exit(false);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Parameters := Parts.GetParameters('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Response := Parts.GetResponse('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Errors := Parts.GetErrors('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Effect := Parts.GetEffect('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Related := Parts.GetRelated('Inventory.AssemblyOrder.Create');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Workflow := Parts.GetWorkflow('Inventory.AssemblyOrder.Create');
        exit(Workflow.Keys().Count() > 0);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Examples := Parts.GetExamples('Inventory.AssemblyOrder.Create');
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Overview := Parts.GetOverview('Inventory.AssemblyOrder.Create');
        exit(Overview <> '');
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Notes := Parts.GetNotes('Inventory.AssemblyOrder.Create');
        exit(Notes <> '');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        AssemblyHeader: Record "Assembly Header";
        Item: Record Item;
        Location: Record Location;
        AssemblyLineManagement: Codeunit "Assembly Line Management";
        DueDateWarning: Codeunit "Asm. Due Date Warning ori";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        RequestValueReader: Codeunit "Request Value Reader ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        ItemNo: Code[20];
        VariantCode: Code[10];
        LocationCode: Code[10];
        BinCode: Code[20];
        UnitOfMeasureCode: Code[10];
        Description: Text[100];
        PostingDate: Date;
        DueDate: Date;
        StartingDate: Date;
        EndingDate: Date;
        Quantity: Decimal;
        QuantityToAssemble: Decimal;
        RefreshLines: Boolean;
        MissingQuantityErr: Label 'quantity must be specified and greater than 0 in the request JSON.', Comment = 'is-IS=Magn verður að vera tilgreint og stærra en 0 í JSON-beiðninni.';
        QuantityExpectedTxt: Label 'A quantity greater than 0 in data.quantity.', Comment = 'is-IS=Magn stærra en 0 í data.quantity.';
        QuantityNextStepTxt: Label 'Send the quantity to assemble in data.quantity.', Comment = 'is-IS=Sendu magnið sem á að setja saman í data.quantity.';
        FieldWriteRestrictedErr: Label 'Field %1 is restricted for write. Cannot use value ''%2''.', Comment = '%1 = field caption, %2 = field value, is-IS=Skrif í reitinn %1 eru takmörkuð. Ekki er hægt að nota gildið ''%2''.';
        ReadOk: Boolean;
        MissingRecordErr: Label '%1 %2 was not found.', Comment = '%1 = parameter name, %2 = requested value; is-IS=%1 %2 fannst ekki.';
        ExistingItemTxt: Label 'An existing item number.', Comment = 'is-IS=Vörunúmer sem er til.';
        ExistingLocationTxt: Label 'An existing location code.', Comment = 'is-IS=Staðsetningarkóði sem er til.';
        LookupNextStepTxt: Label 'Select an existing item and location, then correct every reported value.', Comment = 'is-IS=Veldu vöru og staðsetningu sem eru til og leiðréttu öll tilgreind gildi.';
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();
        ItemNo := CopyStr(Parts.ReadRequestText(RequestJson, 'itemNo', Argument, true, 20), 1, 20);
        VariantCode := CopyStr(Parts.ReadRequestText(RequestJson, 'variantCode', Argument, false, 10), 1, 10);
        LocationCode := CopyStr(Parts.ReadRequestText(RequestJson, 'locationCode', Argument, false, 10), 1, 10);
        BinCode := CopyStr(Parts.ReadRequestText(RequestJson, 'binCode', Argument, false, 20), 1, 20);
        UnitOfMeasureCode := CopyStr(Parts.ReadRequestText(RequestJson, 'unitOfMeasureCode', Argument, false, 10), 1, 10);
        Description := CopyStr(Parts.ReadRequestText(RequestJson, 'description', Argument, false, 100), 1, 100);
        ReadOk := RequestValueReader.TryReadDecimal(Argument, RequestJson, 'quantity', true, Quantity);
        if ReadOk and (Quantity <= 0) then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, MissingQuantityErr, 'quantity', Format(Quantity, 0, 9), QuantityExpectedTxt, QuantityNextStepTxt);
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'postingDate', false, PostingDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'dueDate', false, DueDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'startingDate', false, StartingDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'endingDate', false, EndingDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDecimal(Argument, RequestJson, 'quantityToAssemble', false, QuantityToAssemble) then
            ReadOk := false;
        RefreshLines := true;
        if not RequestValueReader.TryReadBoolean(Argument, RequestJson, 'refreshLines', false, RefreshLines) then
            ReadOk := false;
        if (ItemNo <> '') and not Item.Get(ItemNo) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingRecordErr, 'itemNo', ItemNo), 'itemNo', ItemNo, ExistingItemTxt, LookupNextStepTxt);
        if (LocationCode <> '') and not Location.Get(LocationCode) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingRecordErr, 'locationCode', LocationCode), 'locationCode', LocationCode, ExistingLocationTxt, LookupNextStepTxt);
        CheckItemValues(Argument, ItemNo, VariantCode, UnitOfMeasureCode);
        CheckBin(Argument, LocationCode, BinCode);
        CheckQuantityToAssemble(Argument, Quantity, QuantityToAssemble);
        if Parts.RespondToProblems(Argument) or not ReadOk then
            exit;
        if RequestValueReader.IsFieldWriteRestricted(Database::"Assembly Header", AssemblyHeader.FieldNo("Item No.")) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(FieldWriteRestrictedErr, AssemblyHeader.FieldCaption("Item No."), ItemNo), 'itemNo', ItemNo, ExistingItemTxt, LookupNextStepTxt);
            exit;
        end;
        if PostingDate = 0D then
            PostingDate := WorkDate();
        AssemblyHeader.Init();
        AssemblyHeader."Document Type" := AssemblyHeader."Document Type"::Order;
        AssemblyHeader."No." := '';
        AssemblyHeader.Insert(true);
        AssemblyHeader.SetHideValidationDialog(true);
        BindSubscription(DueDateWarning);
        AssemblyHeader.Validate("Posting Date", PostingDate);
        AssemblyHeader.Validate("Item No.", ItemNo);
        if VariantCode <> '' then
            AssemblyHeader.Validate("Variant Code", VariantCode);
        if LocationCode <> '' then
            AssemblyHeader.Validate("Location Code", LocationCode);
        if UnitOfMeasureCode <> '' then
            AssemblyHeader.Validate("Unit of Measure Code", UnitOfMeasureCode);
        if DueDate <> 0D then
            AssemblyHeader.Validate("Due Date", DueDate);
        if EndingDate <> 0D then
            AssemblyHeader.Validate("Ending Date", EndingDate);
        if StartingDate <> 0D then
            AssemblyHeader.Validate("Starting Date", StartingDate);
        AssemblyHeader.Validate(Quantity, Quantity);
        if BinCode <> '' then
            AssemblyHeader.Validate("Bin Code", BinCode);
        if QuantityToAssemble > 0 then
            AssemblyHeader.Validate("Quantity to Assemble", QuantityToAssemble);
        AssemblyHeader.Modify(true);
        if RefreshLines then begin
            // Rebuild the lines only. Validating "Item No." again would recalculate the dates, unit, bin and quantity to assemble.
            AssemblyLineManagement.UpdateAssemblyLines(AssemblyHeader, AssemblyHeader, AssemblyHeader.FieldNo("Item No."), true, 0, AssemblyHeader.FieldNo("Item No."));
            AssemblyHeader.Modify(true);
        end;
        UnbindSubscription(DueDateWarning);
        if Description <> '' then begin
            AssemblyHeader.Validate(Description, Description);
            AssemblyHeader.Modify(true);
        end;
        AssemblyHeader.Find();
        BuildSuccessResponse(AssemblyHeader, ResponseJson);
        DueDateWarning.AddWarnings(ResponseJson);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    /// <summary>Collects a variant or a unit of measure the item does not have, before the order is inserted (#337).</summary>
    local procedure CheckItemValues(var Argument: Record "Message Argument ori"; ItemNo: Code[20]; VariantCode: Code[10]; UnitOfMeasureCode: Code[10])
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        VariantErr: Label 'Item %1 has no variant %2.', Comment = '%1 = item number, %2 = variant code; is-IS=Vara %1 er ekki með afbrigðið %2.';
        VariantExpectedTxt: Label 'The code of a variant of item %1.', Comment = '%1 = item number; is-IS=Kóði afbrigðis vörunnar %1.';
        VariantNextStepTxt: Label 'Send a variant of the item in data.variantCode, or leave it out.', Comment = 'is-IS=Sendu afbrigði vörunnar í data.variantCode, eða slepptu því.';
        UnitErr: Label 'Item %1 has no unit of measure %2.', Comment = '%1 = item number, %2 = unit of measure code; is-IS=Vara %1 er ekki með mælieininguna %2.';
        UnitExpectedTxt: Label 'The code of a unit of measure of item %1.', Comment = '%1 = item number; is-IS=Kóði mælieiningar vörunnar %1.';
        UnitNextStepTxt: Label 'Send a unit of measure of the item in data.unitOfMeasureCode, or leave it out to use the base unit of measure.', Comment = 'is-IS=Sendu mælieiningu vörunnar í data.unitOfMeasureCode, eða slepptu henni til að nota grunnmælieininguna.';
    begin
        Item.SetLoadFields("No.");
        if not Item.Get(ItemNo) then
            exit;
        ItemVariant.SetLoadFields(Code);
        if VariantCode <> '' then
            if not ItemVariant.Get(ItemNo, VariantCode) then
                Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(VariantErr, ItemNo, VariantCode), 'variantCode', VariantCode, StrSubstNo(VariantExpectedTxt, ItemNo), VariantNextStepTxt);
        ItemUnitOfMeasure.SetLoadFields(Code);
        if UnitOfMeasureCode <> '' then
            if not ItemUnitOfMeasure.Get(ItemNo, UnitOfMeasureCode) then
                Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnitErr, ItemNo, UnitOfMeasureCode), 'unitOfMeasureCode', UnitOfMeasureCode, StrSubstNo(UnitExpectedTxt, ItemNo), UnitNextStepTxt);
    end;

    /// <summary>
    /// Collects a bin that does not exist at the location the order will get, before the order is inserted (#337).
    /// Business Central fills in the default location of Assembly Setup when no location is sent.
    /// </summary>
    local procedure CheckBin(var Argument: Record "Message Argument ori"; LocationCode: Code[10]; BinCode: Code[20])
    var
        AssemblySetup: Record "Assembly Setup";
        Location: Record Location;
        Bin: Record Bin;
        BinErr: Label 'Location %1 has no bin %2.', Comment = '%1 = location code, %2 = bin code; is-IS=Birgðageymslan %1 er ekki með hólfið %2.';
        BinExpectedTxt: Label 'The code of a bin at location %1.', Comment = '%1 = location code; is-IS=Kóði hólfs í birgðageymslunni %1.';
        BinNextStepTxt: Label 'Send a bin of the location in data.binCode, or leave it out.', Comment = 'is-IS=Sendu hólf birgðageymslunnar í data.binCode, eða slepptu því.';
        NoLocationErr: Label 'Bin %1 cannot be used because the order has no location.', Comment = '%1 = bin code; is-IS=Ekki er hægt að nota hólfið %1 því pöntunin er ekki með birgðageymslu.';
        NoLocationExpectedTxt: Label 'A bin at the location of the order.', Comment = 'is-IS=Hólf í birgðageymslu pöntunarinnar.';
        NoLocationNextStepTxt: Label 'Send the location of the bin in data.locationCode, or leave binCode out.', Comment = 'is-IS=Sendu birgðageymslu hólfsins í data.locationCode, eða slepptu binCode.';
    begin
        if BinCode = '' then
            exit;
        if LocationCode = '' then begin
            AssemblySetup.SetLoadFields("Default Location for Orders");
            if AssemblySetup.Get() then
                LocationCode := AssemblySetup."Default Location for Orders";
        end;
        if LocationCode = '' then begin
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(NoLocationErr, BinCode), 'binCode', BinCode, NoLocationExpectedTxt, NoLocationNextStepTxt);
            exit;
        end;
        // An unknown location is reported on its own.
        Location.SetLoadFields(Code);
        if not Location.Get(LocationCode) then
            exit;
        Bin.SetLoadFields(Code);
        if not Bin.Get(LocationCode, BinCode) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(BinErr, LocationCode, BinCode), 'binCode', BinCode, StrSubstNo(BinExpectedTxt, LocationCode), BinNextStepTxt);
    end;

    /// <summary>Collects a quantity to assemble above the order quantity, before the order is inserted (#337).</summary>
    local procedure CheckQuantityToAssemble(var Argument: Record "Message Argument ori"; Quantity: Decimal; QuantityToAssemble: Decimal)
    var
        TooHighErr: Label 'quantityToAssemble %1 is higher than the order quantity, %2.', Comment = '%1 = requested quantity to assemble, %2 = order quantity; is-IS=quantityToAssemble %1 er hærra en magn pöntunarinnar, %2.';
        ExpectedTxt: Label 'A quantity of at most %1.', Comment = '%1 = highest quantity; is-IS=Magn sem er í mesta lagi %1.';
        NextStepTxt: Label 'Send a quantityToAssemble that is not higher than quantity, or leave it out to assemble the whole order.', Comment = 'is-IS=Sendu quantityToAssemble sem er ekki hærra en quantity, eða slepptu því til að setja alla pöntunina saman.';
    begin
        if Quantity <= 0 then
            exit;
        // Business Central rounds both quantities to five decimals before it compares them.
        if Round(QuantityToAssemble, 0.00001) > Round(Quantity, 0.00001) then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(TooHighErr, Format(QuantityToAssemble, 0, 9), Format(Quantity, 0, 9)), 'quantityToAssemble', Format(QuantityToAssemble, 0, 9), StrSubstNo(ExpectedTxt, Format(Quantity, 0, 9)), NextStepTxt);
    end;

    local procedure BuildSuccessResponse(AssemblyHeader: Record "Assembly Header"; var ResponseJson: JsonObject)
    var
        AssemblyLine: Record "Assembly Line";
    begin
        AssemblyLine.SetRange("Document Type", AssemblyHeader."Document Type");
        AssemblyLine.SetRange("Document No.", AssemblyHeader."No.");
        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('documentNo', AssemblyHeader."No.");
        ResponseJson.Add('systemId', Format(AssemblyHeader.SystemId, 0, 4));
        ResponseJson.Add('itemNo', AssemblyHeader."Item No.");
        ResponseJson.Add('variantCode', AssemblyHeader."Variant Code");
        ResponseJson.Add('description', AssemblyHeader.Description);
        ResponseJson.Add('locationCode', AssemblyHeader."Location Code");
        ResponseJson.Add('binCode', AssemblyHeader."Bin Code");
        ResponseJson.Add('unitOfMeasureCode', AssemblyHeader."Unit of Measure Code");
        ResponseJson.Add('quantity', AssemblyHeader.Quantity);
        ResponseJson.Add('quantityToAssemble', AssemblyHeader."Quantity to Assemble");
        ResponseJson.Add('postingDate', Format(AssemblyHeader."Posting Date", 0, 9));
        ResponseJson.Add('dueDate', Format(AssemblyHeader."Due Date", 0, 9));
        ResponseJson.Add('startingDate', Format(AssemblyHeader."Starting Date", 0, 9));
        ResponseJson.Add('endingDate', Format(AssemblyHeader."Ending Date", 0, 9));
        ResponseJson.Add('statusAfter', StatusToText(AssemblyHeader.Status));
        ResponseJson.Add('lineCount', AssemblyLine.Count());
    end;

    local procedure StatusToText(StatusValue: Option Open,Released): Text
    begin
        case StatusValue of
            StatusValue::Open:
                exit('Open');
            StatusValue::Released:
                exit('Released');
        end;
        exit('');
    end;
}
