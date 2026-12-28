namespace Origo.Bifrost.Inventory;

using Microsoft.Pricing.Asset;
using Microsoft.Pricing.PriceList;
using Origo.Bifrost;
using System.Utilities;

/// <summary>
/// stagingId and output of Price.List.Set (#417). Foundation's public Staged Lines ori reads, checks, applies and consumes the
/// staged file. This codeunit adds what belongs to a price list line: the checks of the lines array, the fields that a record
/// may not send, and the rule that an unchanged product is not validated again.
/// </summary>
codeunit 10076972 "Price List Staged ori"
{
    Access = Internal;

    var
        Source: Codeunit "Staged Lines ori";
        NoOfRecords: Integer;
        StagingIdSent: Boolean;
        OutputStaged: Boolean;
        MessageTypeTok: Label 'Price.List.Set', Locked = true;
        LineNoTok: Label 'LineNo_', Locked = true;
        AssetTypeTok: Label 'AssetType', Locked = true;
        ProductNoTok: Label 'ProductNo_', Locked = true;
        AmountTypeTok: Label 'AmountType', Locked = true;
        CurrencyCodeTok: Label 'CurrencyCode', Locked = true;
        AllowLineDiscTok: Label 'AllowLineDisc_', Locked = true;
        AllowInvoiceDiscTok: Label 'AllowInvoiceDisc_', Locked = true;
        MinimumQuantityTok: Label 'MinimumQuantity', Locked = true;
        UnitPriceTok: Label 'UnitPrice', Locked = true;
        DirectUnitCostTok: Label 'DirectUnitCost', Locked = true;
        UnitCostTok: Label 'UnitCost', Locked = true;
        LineDiscountTok: Label 'LineDiscount_', Locked = true;
        RecordTok: Label 'stagingId[%1]', Comment = '%1 = 1-based record index', Locked = true;
        RecordFieldTok: Label 'stagingId[%1].fields.%2', Comment = '%1 = 1-based record index, %2 = jsonName', Locked = true;

    /// <summary>Reads output and stagingId and loads the staged file. Nothing is written.</summary>
    /// <param name="Request">The request.</param>
    /// <param name="Argument">Receives the error response.</param>
    /// <returns>True when the request may go on; false when the error response is set.</returns>
    procedure ReadRequest(Request: JsonObject; var Argument: Record "Message Argument ori"): Boolean
    begin
        if not Source.ReadOutput(Request, OutputStaged, Argument) then
            exit(false);
        StagingIdSent := Source.HasStagingId(Request);
        if StagingIdSent then
            exit(Source.Load(Request, NoOfRecords, Argument));
        exit(true);
    end;

    /// <summary>Whether the lines come from a staged file.</summary>
    /// <returns>True when the request sends stagingId.</returns>
    procedure HasStagedInput(): Boolean
    begin
        exit(StagingIdSent);
    end;

    /// <summary>Checks every record before the first write and answers all problems together.</summary>
    /// <param name="ListCode">The price list of the request; it may be new.</param>
    /// <param name="PriceType">The price type of the list.</param>
    /// <param name="Argument">Collects the problems and receives the error response.</param>
    /// <returns>True when every record can be written.</returns>
    procedure CheckRecords(ListCode: Code[20]; PriceType: Enum "Price Type"; var Argument: Record "Message Argument ori"): Boolean
    var
        RecordFields: JsonObject;
        FirstRecordOfLine: Dictionary of [Integer, Integer];
        LineNo: Integer;
        RecordIndex: Integer;
    begin
        for RecordIndex := 1 to NoOfRecords do begin
            RecordFields := Source.GetRecord(RecordIndex, Argument);
            CheckRefusedFields(RecordIndex, RecordFields, PriceType, Argument);
            LineNo := CheckLineNo(RecordIndex, RecordFields, FirstRecordOfLine, Argument);
            CheckProduct(RecordIndex, RecordFields, ListCode, LineNo, Argument);
            CheckNumbers(RecordIndex, RecordFields, PriceType, Argument);
        end;
        // Adds the problems with field names, write access and value formats, and answers them with the ones above.
        exit(Source.Precheck(Database::"Price List Line", AcceptedKeyFields(), Argument));
    end;

    /// <summary>
    /// Adds or changes one line for every record and then takes the staged file. An error is raised, so that the caller's
    /// transaction rolls back the list and its lines and brings the file back.
    /// </summary>
    /// <param name="Header">The price list, already written.</param>
    /// <param name="Argument">Receives the record context and a raised error.</param>
    /// <returns>One entry for every line, in the order of the file.</returns>
    procedure WriteLines(Header: Record "Price List Header"; var Argument: Record "Message Argument ori") WrittenLines: JsonArray
    var
        WorkingCopy: Codeunit "Staged Lines ori";
        RecordIndex: Integer;
        WorkingCopyUsed: Boolean;
    begin
        WorkingCopyUsed := CreateWorkingCopy(Header, WorkingCopy, Argument);
        for RecordIndex := 1 to NoOfRecords do
            if WorkingCopyUsed then
                WriteLine(Header, WorkingCopy, RecordIndex, WrittenLines, Argument)
            else
                WriteLine(Header, Source, RecordIndex, WrittenLines, Argument);
        if WorkingCopyUsed then
            WorkingCopy.Consume(Argument);
        Source.Consume(Argument);
        Argument.ClearErrorContext();
    end;

    /// <summary>Adds one entry about a written line, for output staged.</summary>
    /// <param name="WrittenLines">Receives the entry.</param>
    /// <param name="LineNo">The line number.</param>
    /// <param name="Created">True for a new line, false for a changed line.</param>
    procedure AddWrittenLine(var WrittenLines: JsonArray; LineNo: Integer; Created: Boolean)
    var
        WrittenLine: JsonObject;
    begin
        WrittenLine.Add('lineNo', LineNo);
        WrittenLine.Add('created', Created);
        WrittenLines.Add(WrittenLine);
    end;

    /// <summary>With output staged: stores the written lines in a new staged file and adds staged and stagingId to the answer.</summary>
    /// <param name="WrittenLines">The written lines.</param>
    /// <param name="Response">The answer.</param>
    procedure AddOutput(WrittenLines: JsonArray; var Response: JsonObject)
    begin
        if OutputStaged then
            Source.AddStagedOutput(WrittenLines, 'price-list-lines.json', MessageTypeTok, Response);
    end;

    /// <summary>Answers an error of Business Central on the staged path, with the record and the field as parameter.</summary>
    /// <param name="NextStep">The next step of the answer.</param>
    /// <param name="Argument">Receives the error response.</param>
    procedure RespondWithNativeError(NextStep: Text; var Argument: Record "Message Argument ori")
    var
        ErrorText: Text;
        PrefixLength: Integer;
    begin
        // WriteLine has set the record as context. An error from the validation of a field starts with stagingId[n].fields.<jsonName>.
        ErrorText := GetLastErrorText();
        PrefixLength := StrPos(ErrorText, ': ') - 1;
        if ErrorText.StartsWith('stagingId[') and (PrefixLength > 0) then
            Argument.SetErrorContext(CopyStr(ErrorText, 1, PrefixLength), '', NextStep);
        Argument.RespondWithLastError();
    end;

    /// <summary>Help: the fields that the request parameters or Business Central set for the whole list.</summary>
    /// <returns>The jsonNames.</returns>
    procedure GetHeaderFieldNames() FieldNames: List of [Text]
    begin
        FieldNames.AddRange('PriceType', 'SourceGroup', 'SourceType', 'SourceNo_', 'ParentSourceNo_', 'SourceID', 'AssigntoNo_', 'AssigntoParentNo_', 'Status');
    end;

    /// <summary>Help: fields that are a second name for another field of the line.</summary>
    /// <returns>The jsonName of each field, and the jsonName to send instead.</returns>
    procedure GetSecondNames() FieldNames: Dictionary of [Text, Text]
    begin
        FieldNames.Add('AssetNo_', ProductNoTok);
        FieldNames.Add('AssetID', ProductNoTok);
        FieldNames.Add('VariantCodeLookup', 'VariantCode');
        FieldNames.Add('UnitofMeasureCodeLookup', 'UnitofMeasureCode');
    end;

    local procedure CheckRefusedFields(RecordIndex: Integer; RecordFields: JsonObject; PriceType: Enum "Price Type"; var Argument: Record "Message Argument ori")
    var
        HeaderFields: List of [Text];
        SecondNames: Dictionary of [Text, Text];
        FieldKey: Text;
        HeaderFieldErr: Label 'Record %1 sends %2. This value belongs to the price list, not to a record.', Comment = '%1 = 1-based record index, %2 = jsonName, is-IS=Færsla %1 sendir %2. Þetta gildi tilheyrir verðlistanum, ekki færslu.';
        HeaderFieldExpectedTxt: Label 'no field that belongs to the price list', Comment = 'is-IS=enginn reitur sem tilheyrir verðlistanum';
        HeaderFieldNextTxt: Label 'Remove %1 from the record. The parameters of the request set the price list.', Comment = '%1 = jsonName, is-IS=Fjarlægðu %1 úr færslunni. Færibreytur beiðninnar stilla verðlistann.';
        SecondNameErr: Label 'Record %1 sends %2, which is another name for %3.', Comment = '%1 = 1-based record index, %2 = jsonName that was sent, %3 = jsonName to use, is-IS=Færsla %1 sendir %2, sem er annað heiti á %3.';
        PriceFieldErr: Label 'Record %1 sends %2, but the price of a line in this list is in %3.', Comment = '%1 = 1-based record index, %2 = jsonName that was sent, %3 = jsonName to use, is-IS=Færsla %1 sendir %2, en verð línu í þessum lista er í %3.';
        UseFieldNextTxt: Label 'Remove %1 from the record and send %2 instead.', Comment = '%1 = jsonName that was sent, %2 = jsonName to use, is-IS=Fjarlægðu %1 úr færslunni og sendu %2 í staðinn.';
    begin
        HeaderFields := GetHeaderFieldNames();
        SecondNames := GetSecondNames();
        foreach FieldKey in RecordFields.Keys() do
            case true of
                HeaderFields.Contains(FieldKey):
                    AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, FieldKey, RecordFields, StrSubstNo(HeaderFieldErr, RecordIndex, FieldKey), HeaderFieldExpectedTxt, StrSubstNo(HeaderFieldNextTxt, FieldKey), Argument);
                SecondNames.ContainsKey(FieldKey):
                    AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, FieldKey, RecordFields, StrSubstNo(SecondNameErr, RecordIndex, FieldKey, SecondNames.Get(FieldKey)), SecondNames.Get(FieldKey), StrSubstNo(UseFieldNextTxt, FieldKey, SecondNames.Get(FieldKey)), Argument);
                IsPriceFieldOfOtherType(FieldKey, PriceType):
                    AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, FieldKey, RecordFields, StrSubstNo(PriceFieldErr, RecordIndex, FieldKey, PriceFieldName(PriceType)), PriceFieldName(PriceType), StrSubstNo(UseFieldNextTxt, FieldKey, PriceFieldName(PriceType)), Argument);
            end;
    end;

    local procedure IsPriceFieldOfOtherType(FieldKey: Text; PriceType: Enum "Price Type"): Boolean
    begin
        if PriceType = PriceType::Sale then
            exit(FieldKey in [DirectUnitCostTok, UnitCostTok]);
        exit(FieldKey = UnitPriceTok);
    end;

    local procedure PriceFieldName(PriceType: Enum "Price Type"): Text
    begin
        if PriceType = PriceType::Sale then
            exit(UnitPriceTok);
        exit(DirectUnitCostTok);
    end;

    /// <summary>Returns the line number, or 0 when it is missing or refused.</summary>
    local procedure CheckLineNo(RecordIndex: Integer; RecordFields: JsonObject; var FirstRecordOfLine: Dictionary of [Integer, Integer]; var Argument: Record "Message Argument ori"): Integer
    var
        LineNo: Integer;
        ValueText: Text;
        LineNoErr: Label 'The line number in record %1 is not a whole number from 1.', Comment = '%1 = 1-based record index, is-IS=Línunúmerið í færslu %1 er ekki heil tala frá og með 1.';
        LineNoExpectedTxt: Label 'a whole number from 1', Comment = 'is-IS=heil tala frá og með 1';
        LineNoNextTxt: Label 'Send in %1 the number of the line to add or change.', Comment = '%1 = jsonName, is-IS=Sendu í %1 númer línunnar sem á að bæta við eða breyta.';
        DuplicateErr: Label 'Records %1 and %2 have the same line number.', Comment = '%1 = 1-based index of the first record, %2 = 1-based index of the later record, is-IS=Færslur %1 og %2 hafa sama línunúmer.';
        DuplicateExpectedTxt: Label 'a line number that no other record has', Comment = 'is-IS=línunúmer sem engin önnur færsla hefur';
        DuplicateNextTxt: Label 'Send one record for each line.', Comment = 'is-IS=Sendu eina færslu fyrir hverja línu.';
    begin
        if IsMissing(RecordFields, LineNoTok) then begin
            AddMissing(RecordIndex, LineNoTok, RecordFields, Argument);
            exit(0);
        end;
        // Precheck reports a value that is not a number.
        if not TryGetText(RecordFields, LineNoTok, ValueText) then
            exit(0);
        if not Evaluate(LineNo, ValueText, 9) then
            exit(0);
        if LineNo < 1 then begin
            AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, LineNoTok, RecordFields, StrSubstNo(LineNoErr, RecordIndex), LineNoExpectedTxt, StrSubstNo(LineNoNextTxt, LineNoTok), Argument);
            exit(0);
        end;
        if FirstRecordOfLine.ContainsKey(LineNo) then
            AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, LineNoTok, RecordFields, StrSubstNo(DuplicateErr, FirstRecordOfLine.Get(LineNo), RecordIndex), DuplicateExpectedTxt, DuplicateNextTxt, Argument)
        else
            FirstRecordOfLine.Add(LineNo, RecordIndex);
        exit(LineNo);
    end;

    local procedure CheckProduct(RecordIndex: Integer; RecordFields: JsonObject; ListCode: Code[20]; LineNo: Integer; var Argument: Record "Message Argument ori")
    var
        Line: Record "Price List Line";
        Process: Codeunit "Price List Process ori";
        AssetType: Enum "Price Asset Type";
        ProductNo: Text;
        Exists: Boolean;
        MissingProductErr: Label 'Record %1: %2 %3 does not exist.', Comment = '%1 = 1-based record index, %2 = product type, %3 = product number, is-IS=Færsla %1: %2 %3 er ekki til.';
        MissingProductExpectedTxt: Label 'a product that exists', Comment = 'is-IS=vara eða forði sem er til';
        MissingProductNextTxt: Label 'Send in %1 a number that exists for the type %2, or send the correct type in %3.', Comment = '%1 = jsonName of the product number, %2 = product type, %3 = jsonName of the product type, is-IS=Sendu í %1 númer sem er til fyrir tegundina %2 eða sendu rétta tegund í %3.';
    begin
        if LineNo > 0 then
            Exists := Line.Get(ListCode, LineNo);
        if not Exists then
            Line.Init();
        AssetType := Line."Asset Type";
        if not CheckAssetType(RecordIndex, RecordFields, AssetType, Argument) then
            AssetType := AssetType::" ";
        if IsMissing(RecordFields, ProductNoTok) then begin
            AddMissing(RecordIndex, ProductNoTok, RecordFields, Argument);
            exit;
        end;
        if AssetType = AssetType::" " then
            exit;
        // Without a usable line number the type of an existing line is not known.
        if (LineNo = 0) and not RecordFields.Contains(AssetTypeTok) then
            exit;
        if not TryGetText(RecordFields, ProductNoTok, ProductNo) then
            exit;
        if StrLen(ProductNo) > MaxStrLen(Line."Product No.") then
            exit;
        if Exists and IsSameProduct(Line, AssetType, ProductNo) then
            exit;
        if not Process.ProductExists(AssetType, CopyStr(ProductNo, 1, MaxStrLen(Line."Product No."))) then
            AddProblem("Bifrost Error Code ori"::RecordNotFound, RecordIndex, ProductNoTok, RecordFields, StrSubstNo(MissingProductErr, RecordIndex, AssetType, ProductNo), MissingProductExpectedTxt, StrSubstNo(MissingProductNextTxt, ProductNoTok, AssetType, AssetTypeTok), Argument);
    end;

    /// <summary>Returns the type of the record, or leaves the type of the line when the record sends none. False when it is not usable.</summary>
    local procedure CheckAssetType(RecordIndex: Integer; RecordFields: JsonObject; var AssetType: Enum "Price Asset Type"; var Argument: Record "Message Argument ori"): Boolean
    var
        Process: Codeunit "Price List Process ori";
        TypeName: Text;
        AssetTypeErr: Label 'Record %1 has a product type that this message type does not accept.', Comment = '%1 = 1-based record index, is-IS=Færsla %1 er með tegund sem þessi skilaboðategund tekur ekki við.';
        AssetTypeNextTxt: Label 'Send one of the expected names exactly as written, or leave %1 out to keep the type of the line. A new line is then an item.', Comment = '%1 = jsonName, is-IS=Sendu eitt af heitunum sem búist er við, nákvæmlega eins ritað, eða slepptu %1 til að halda tegund línunnar. Ný lína verður þá vara.';
        AssetTypesTok: Label 'Item, Resource, Resource Group, Item Discount Group, G/L Account', Locked = true;
    begin
        if not RecordFields.Contains(AssetTypeTok) then
            exit(true);
        if not TryGetText(RecordFields, AssetTypeTok, TypeName) then
            exit(false);
        if Process.IsAcceptedAssetType(TypeName) then begin
            AssetType := Process.RequestedAssetType(TypeName, AssetType);
            exit(true);
        end;
        // Precheck reports a value that the field itself does not know, so only the others are reported here.
        if IsValueOfAssetTypeField(TypeName) then
            AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, AssetTypeTok, RecordFields, StrSubstNo(AssetTypeErr, RecordIndex), AssetTypesTok, StrSubstNo(AssetTypeNextTxt, AssetTypeTok), Argument);
        exit(false);
    end;

    local procedure IsValueOfAssetTypeField(TypeName: Text): Boolean
    var
        Ordinal: Integer;
    begin
        foreach Ordinal in Enum::"Price Asset Type".Ordinals() do
            if (TypeName = Format(Ordinal, 0, 9)) or (TypeName = Format(Enum::"Price Asset Type".FromInteger(Ordinal))) then
                exit(true);
        exit(Enum::"Price Asset Type".Names().Contains(TypeName));
    end;

    local procedure CheckNumbers(RecordIndex: Integer; RecordFields: JsonObject; PriceType: Enum "Price Type"; var Argument: Record "Message Argument ori")
    var
        Value: Decimal;
        DiscountErr: Label 'The line discount in record %1 is not from 0 to 100.', Comment = '%1 = 1-based record index, is-IS=Línuafslátturinn í færslu %1 er ekki á bilinu 0 til 100.';
        DiscountExpectedTxt: Label 'a number from 0 to 100', Comment = 'is-IS=tala frá 0 til 100';
        DiscountNextTxt: Label 'Send the discount as a percentage from 0 to 100.', Comment = 'is-IS=Sendu afsláttinn sem prósentu frá 0 til 100.';
    begin
        CheckNotNegative(RecordIndex, RecordFields, MinimumQuantityTok, Argument);
        CheckNotNegative(RecordIndex, RecordFields, PriceFieldName(PriceType), Argument);
        if TryGetDecimal(RecordFields, LineDiscountTok, Value) then
            if (Value < 0) or (Value > 100) then
                AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, LineDiscountTok, RecordFields, StrSubstNo(DiscountErr, RecordIndex), DiscountExpectedTxt, DiscountNextTxt, Argument);
    end;

    local procedure CheckNotNegative(RecordIndex: Integer; RecordFields: JsonObject; FieldKey: Text; var Argument: Record "Message Argument ori")
    var
        Value: Decimal;
        NegativeErr: Label 'Record %1 has a negative number in %2.', Comment = '%1 = 1-based record index, %2 = jsonName, is-IS=Færsla %1 er með neikvæða tölu í %2.';
        NegativeExpectedTxt: Label '0 or a higher number', Comment = 'is-IS=0 eða hærri tala';
        NegativeNextTxt: Label 'Send 0 or a higher number in %1.', Comment = '%1 = jsonName, is-IS=Sendu 0 eða hærri tölu í %1.';
    begin
        if TryGetDecimal(RecordFields, FieldKey, Value) then
            if Value < 0 then
                AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, FieldKey, RecordFields, StrSubstNo(NegativeErr, RecordIndex, FieldKey), NegativeExpectedTxt, StrSubstNo(NegativeNextTxt, FieldKey), Argument);
    end;

    /// <summary>
    /// Validating an unchanged product again resets the unit, the variant and other values of the line, and Apply validates every
    /// field that a record sends. When a record repeats the type or the product of its line, the records are staged again without
    /// those fields, in the same number and order.
    /// </summary>
    /// <returns>False when nothing was left out and the file of the caller is applied as it is.</returns>
    local procedure CreateWorkingCopy(Header: Record "Price List Header"; var WorkingCopy: Codeunit "Staged Lines ori"; var Argument: Record "Message Argument ori"): Boolean
    var
        BlobStaging: Codeunit "Blob Staging ori";
        TempBlob: Codeunit "Temp Blob";
        RecordFields: JsonObject;
        RecordJson: JsonObject;
        Request: JsonObject;
        Records: JsonArray;
        RecordOutStream: OutStream;
        RecordInStream: InStream;
        RecordIndex: Integer;
        RecordsLoaded: Integer;
        AnyLeftOut: Boolean;
        WorkingCopyErr: Label 'The records of the staged file could not be prepared. Nothing was written and the file was kept.', Comment = 'is-IS=Ekki tókst að undirbúa færslur vistuðu skrárinnar. Ekkert var skrifað og skráin var ekki notuð.';
    begin
        for RecordIndex := 1 to NoOfRecords do begin
            SetContext(RecordIndex, Argument);
            RecordFields := Source.GetRecord(RecordIndex, Argument);
            if RemoveUnchangedProduct(Header, RecordFields) then
                AnyLeftOut := true;
            Clear(RecordJson);
            RecordJson.Add('fields', RecordFields);
            Records.Add(RecordJson);
        end;
        if not AnyLeftOut then
            exit(false);
        TempBlob.CreateOutStream(RecordOutStream, TextEncoding::UTF8);
        Records.WriteTo(RecordOutStream);
        TempBlob.CreateInStream(RecordInStream, TextEncoding::UTF8);
        Request.Add('stagingId', Format(BlobStaging.Create(RecordInStream, 'price-list-lines-work.json', 'application/json', MessageTypeTok), 0, 4));
        if not WorkingCopy.Load(Request, RecordsLoaded, Argument) then
            Error(WorkingCopyErr);
        if RecordsLoaded <> NoOfRecords then
            Error(WorkingCopyErr);
        if not WorkingCopy.Precheck(Database::"Price List Line", AcceptedKeyFields(), Argument) then
            Error(WorkingCopyErr);
        exit(true);
    end;

    local procedure RemoveUnchangedProduct(Header: Record "Price List Header"; var RecordFields: JsonObject) LeftOut: Boolean
    var
        Line: Record "Price List Line";
        Process: Codeunit "Price List Process ori";
        AssetType: Enum "Price Asset Type";
        Created: Boolean;
    begin
        Created := Process.FindOrInitLine(Header, GetLineNo(RecordFields), Line);
        AssetType := Process.RequestedAssetType(GetText(RecordFields, AssetTypeTok), Line."Asset Type");
        if not Created then
            if IsSameProduct(Line, AssetType, GetText(RecordFields, ProductNoTok)) then
                LeftOut := RecordFields.Remove(ProductNoTok);
        if RecordFields.Contains(AssetTypeTok) and (AssetType = Line."Asset Type") then
            LeftOut := RecordFields.Remove(AssetTypeTok) or LeftOut;
    end;

    local procedure WriteLine(Header: Record "Price List Header"; var StagedLines: Codeunit "Staged Lines ori"; RecordIndex: Integer; var WrittenLines: JsonArray; var Argument: Record "Message Argument ori")
    var
        Line: Record "Price List Line";
        StoredLine: Record "Price List Line";
        Process: Codeunit "Price List Process ori";
        RecRef: RecordRef;
        RecordFields: JsonObject;
        Created: Boolean;
    begin
        SetContext(RecordIndex, Argument);
        RecordFields := StagedLines.GetRecord(RecordIndex, Argument);
        Created := Process.FindOrInitLine(Header, GetLineNo(RecordFields), Line);
        StoredLine := Line;
        RecRef.GetTable(Line);
        StagedLines.Apply(RecRef, RecordIndex, GetFixedOrder(Header."Price Type"), Argument);
        RecRef.SetTable(Line);
        RecRef.Close();
        RepeatSkippedValidation(StoredLine, RecordIndex, RecordFields, Line, Argument);
        SetContext(RecordIndex, Argument);
        if Created then
            Line.Insert(true)
        else
            Line.Modify(true);
        AddWrittenLine(WrittenLines, Line."Line No.", Created);
    end;

    /// <summary>
    /// Price List Line leaves the validation of Amount Type and Currency Code when the value equals xRec. Apply assigns a value
    /// before it validates it, so both are always equal to xRec there. They are validated here from the value before the change.
    /// </summary>
    local procedure RepeatSkippedValidation(StoredLine: Record "Price List Line"; RecordIndex: Integer; RecordFields: JsonObject; var Line: Record "Price List Line"; var Argument: Record "Message Argument ori")
    var
        TempPriceAsset: Record "Price Asset" temporary;
        AppliedLine: Record "Price List Line";
    begin
        AppliedLine := Line;
        if RecordFields.Contains(AmountTypeTok) then begin
            SetFieldContext(RecordIndex, AmountTypeTok, Argument);
            // An item discount group holds discounts only.
            Line.CopyTo(TempPriceAsset);
            TempPriceAsset.ValidateAssetNo();
            if TempPriceAsset."Amount Type" <> TempPriceAsset."Amount Type"::Any then begin
                Line.TestField("Amount Type", TempPriceAsset."Amount Type");
                StoredLine."Amount Type" := TempPriceAsset."Amount Type";
            end;
            if AppliedLine."Amount Type" <> StoredLine."Amount Type" then begin
                Line."Amount Type" := StoredLine."Amount Type";
                Line.Validate("Amount Type", AppliedLine."Amount Type");
                // The fixed order puts Amount Type before these, so a sent value wins over the one from the header.
                if RecordFields.Contains(AllowLineDiscTok) then
                    Line."Allow Line Disc." := AppliedLine."Allow Line Disc.";
                if RecordFields.Contains(AllowInvoiceDiscTok) then
                    Line."Allow Invoice Disc." := AppliedLine."Allow Invoice Disc.";
            end;
        end;
        if AppliedLine."Currency Code" <> StoredLine."Currency Code" then begin
            SetFieldContext(RecordIndex, CurrencyCodeTok, Argument);
            Line."Currency Code" := StoredLine."Currency Code";
            Line.Validate("Currency Code", AppliedLine."Currency Code");
        end;
    end;

    local procedure GetFixedOrder(PriceType: Enum "Price Type") FixedOrder: List of [Integer]
    var
        Line: Record "Price List Line";
    begin
        FixedOrder.Add(Line.FieldNo("Asset Type"));
        FixedOrder.Add(Line.FieldNo("Product No."));
        FixedOrder.Add(Line.FieldNo("Variant Code"));
        FixedOrder.Add(Line.FieldNo("Work Type Code"));
        FixedOrder.Add(Line.FieldNo("Unit of Measure Code"));
        FixedOrder.Add(Line.FieldNo("Amount Type"));
        FixedOrder.Add(Line.FieldNo("Minimum Quantity"));
        FixedOrder.Add(Line.FieldNo("Starting Date"));
        FixedOrder.Add(Line.FieldNo("Ending Date"));
        if PriceType = PriceType::Sale then
            FixedOrder.Add(Line.FieldNo("Unit Price"))
        else
            FixedOrder.Add(Line.FieldNo("Direct Unit Cost"));
        FixedOrder.Add(Line.FieldNo("Line Discount %"));
    end;

    local procedure AcceptedKeyFields() FieldNumbers: List of [Integer]
    var
        Line: Record "Price List Line";
    begin
        FieldNumbers.Add(Line.FieldNo("Line No."));
    end;

    // The same comparison as for the lines array.
    local procedure IsSameProduct(Line: Record "Price List Line"; AssetType: Enum "Price Asset Type"; ProductNo: Text): Boolean
    begin
        exit((AssetType = Line."Asset Type") and (Line."Product No." = UpperCase(ProductNo)));
    end;

    // SetRecordContext serves a call that Foundation answers (Omit Commit), SetErrorContext the answer of this app.
    local procedure SetContext(RecordIndex: Integer; var Argument: Record "Message Argument ori")
    begin
        Argument.SetErrorContext(StrSubstNo(RecordTok, RecordIndex), '', NativeNextStep());
        Source.SetRecordContext(RecordIndex, Argument);
    end;

    local procedure SetFieldContext(RecordIndex: Integer; FieldKey: Text; var Argument: Record "Message Argument ori")
    begin
        Argument.SetErrorContext(StrSubstNo(RecordFieldTok, RecordIndex, FieldKey), '', NativeNextStep());
    end;

    /// <summary>The next step after an error of Business Central on the staged path.</summary>
    /// <returns>The translated text.</returns>
    procedure NativeNextStep(): Text
    var
        NativeNextTxt: Label 'Correct the value in the staged file and send the file again. After a normal call nothing was written and the file was kept. With Omit Commit the caller must roll back.', Comment = 'is-IS=Leiðréttu gildið í vistuðu skránni og sendu skrána aftur. Eftir venjulegt kall var ekkert skrifað og skráin ekki notuð. Með Omit Commit verður kallandi að bakfæra.';
    begin
        exit(NativeNextTxt);
    end;

    local procedure AddMissing(RecordIndex: Integer; FieldKey: Text; RecordFields: JsonObject; var Argument: Record "Message Argument ori")
    var
        MissingErr: Label 'Record %1 has no value in %2.', Comment = '%1 = 1-based record index, %2 = jsonName, is-IS=Færslu %1 vantar gildi í %2.';
        MissingExpectedTxt: Label 'a value in every record', Comment = 'is-IS=gildi í hverri færslu';
        MissingNextTxt: Label 'Send %1 in every record, also for a line that exists.', Comment = '%1 = jsonName, is-IS=Sendu %1 í hverri færslu, líka fyrir línu sem er til.';
    begin
        AddProblem("Bifrost Error Code ori"::InvalidParameter, RecordIndex, FieldKey, RecordFields, StrSubstNo(MissingErr, RecordIndex, FieldKey), MissingExpectedTxt, StrSubstNo(MissingNextTxt, FieldKey), Argument);
    end;

    local procedure AddProblem(ErrorCode: Enum "Bifrost Error Code ori"; RecordIndex: Integer; FieldKey: Text; RecordFields: JsonObject; ErrorText: Text; Expected: Text; NextStep: Text; var Argument: Record "Message Argument ori")
    begin
        Argument.AddError(ErrorCode, ErrorText, StrSubstNo(RecordFieldTok, RecordIndex, FieldKey), GetText(RecordFields, FieldKey), Expected, NextStep);
    end;

    /// <summary>True when the field is not sent or is blank text. A null, an object or an array is reported by Precheck.</summary>
    local procedure IsMissing(RecordFields: JsonObject; FieldKey: Text): Boolean
    var
        ValueText: Text;
    begin
        if not RecordFields.Contains(FieldKey) then
            exit(true);
        if TryGetText(RecordFields, FieldKey, ValueText) then
            exit(ValueText.Trim() = '');
        exit(false);
    end;

    local procedure TryGetText(RecordFields: JsonObject; FieldKey: Text; var ValueText: Text): Boolean
    var
        Token: JsonToken;
    begin
        ValueText := '';
        if not RecordFields.Get(FieldKey, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        if Token.AsValue().IsNull() then
            exit(false);
        ValueText := Token.AsValue().AsText();
        exit(true);
    end;

    local procedure TryGetDecimal(RecordFields: JsonObject; FieldKey: Text; var Value: Decimal): Boolean
    var
        ValueText: Text;
    begin
        if not TryGetText(RecordFields, FieldKey, ValueText) then
            exit(false);
        exit(Evaluate(Value, ValueText, 9));
    end;

    local procedure GetText(RecordFields: JsonObject; FieldKey: Text) ValueText: Text
    begin
        if not TryGetText(RecordFields, FieldKey, ValueText) then
            ValueText := '';
    end;

    local procedure GetLineNo(RecordFields: JsonObject) LineNo: Integer
    begin
        Evaluate(LineNo, GetText(RecordFields, LineNoTok), 9);
    end;
}
