namespace Origo.Bifrost.Inventory;

using Microsoft.CRM.Campaign;
using Microsoft.CRM.Contact;
using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.Asset;
using Microsoft.Pricing.Calculation;
using Microsoft.Pricing.PriceList;
using Microsoft.Pricing.Source;
using Microsoft.Projects.Project.Job;
using Microsoft.Projects.Resources.Resource;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Pricing;
using Origo.Bifrost;

/// <summary>Runs native price-list upserts or activation in one Codeunit.Run transaction.</summary>
codeunit 10076982 "Price List Process ori"
{
    Access = Internal;
    TableNo = "Message Argument ori";

    var
        Staged: Codeunit "Price List Staged ori";
        InvalidRequestLbl: Label 'Invalid price-list parameter: %1.', Comment = '%1 = parameter, is-IS=Ógild verðlistafæribreyta: %1.';
        CorrectRequestLbl: Label 'Correct %1 using the Price.List.Set or Price.List.Activate help and retry.', Comment = '%1 = parameter, is-IS=Leiðréttu %1 samkvæmt hjálp fyrir Price.List.Set eða Price.List.Activate og reyndu aftur.';
        LinesNextLbl: Label 'Send 1 to 200 lines in lines, or stage a file with the lines and send its stagingId.', Comment = 'is-IS=Sendu 1 til 200 línur í lines eða vistaðu skrá með línunum og sendu stagingId hennar.';
        DraftRequiredLbl: Label 'Price list %1 must be Draft.', Comment = '%1 = list code, is-IS=Verðlisti %1 verður að vera í stöðunni Drög.';
        DraftNextLbl: Label 'Use the Price Lists page to review the list and change it to Draft before retrying.', Comment = 'is-IS=Notaðu síðuna Verðlistar til að yfirfara listann og breyta honum í Drög áður en reynt er aftur.';
        MissingListLbl: Label 'Price list %1 does not exist.', Comment = '%1 = list code, is-IS=Verðlisti %1 er ekki til.';
        MissingNextLbl: Label 'Create the list with Price.List.Set first.', Comment = 'is-IS=Stofnaðu listann fyrst með Price.List.Set.';
        MissingSourceLbl: Label '%1 %2 does not exist.', Comment = '%1 = source type, for example Customer, %2 = number, is-IS=%1 %2 er ekki til.';
        MissingSourceNextLbl: Label 'Send in sourceNo a number that exists for the type %1, or send the correct type in sourceType.', Comment = '%1 = source type, for example Customer, is-IS=Sendu í sourceNo númer sem er til fyrir tegundina %1 eða sendu rétta tegund í sourceType.';
        MissingProductLbl: Label 'Price list line %1: %2 %3 does not exist.', Comment = '%1 = line number, %2 = product type, %3 = product number, is-IS=Verðlistalína %1: %2 %3 er ekki til.';
        MissingProductNextLbl: Label 'Send in productNo a number that exists for the type %1, or send the correct type in assetType.', Comment = '%1 = product type, is-IS=Sendu í productNo númer sem er til fyrir tegundina %1 eða sendu rétta tegund í assetType.';
        DuplicateLbl: Label 'Price list %1 has conflicting price lines.', Comment = '%1 = list code, is-IS=Verðlisti %1 inniheldur verðlínur sem stangast á.';
        DuplicateNextLbl: Label 'Review conflicts in the response and correct their product, source, quantity, unit or date ranges on the Price Lists page, then retry activation.', Comment = 'is-IS=Yfirfarðu árekstra í svarinu og leiðréttu vöru, uppruna, magn, einingu eða dagsetningabil á síðunni Verðlistar áður en virkjun er reynd aftur.';
        EmptyListLbl: Label 'The price list has no lines to activate.', Comment = 'is-IS=Verðlistinn hefur engar línur til að virkja.';
        EmptyNextLbl: Label 'Add lines with Price.List.Set before activation.', Comment = 'is-IS=Bættu við línum með Price.List.Set áður en virkjað er.';
        FeatureOffLbl: Label 'Business Central does not use price lists in this company: the feature "New sales pricing experience" is off or its data update is not finished.', Comment = 'is-IS=Business Central notar ekki verðlista í þessu fyrirtæki: slökkt er á eiginleikanum "New sales pricing experience" eða gagnauppfærslu hans er ekki lokið.';
        FeatureNextLbl: Label 'Ask an administrator to turn on "New sales pricing experience" on the Feature Management page and to finish its data update, then retry. The feature cannot be turned off again.', Comment = 'is-IS=Biddu kerfisstjóra um að kveikja á "New sales pricing experience" á síðunni Eiginleikastjórnun og ljúka gagnauppfærslu eiginleikans og reyndu svo aftur. Ekki er hægt að slökkva aftur á eiginleikanum.';

    trigger OnRun()
    var
        PriceCalculationMgt: Codeunit "Price Calculation Mgt.";
    begin
        // First, and inside this codeunit: the platform can insert its feature status record on the first read in a
        // company, and an open write transaction in the caller would make its Codeunit.Run fail.
        if not PriceCalculationMgt.IsExtendedPriceCalculationEnabled() then begin
            Rec.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, FeatureOffLbl, '', '', '', FeatureNextLbl);
            exit;
        end;
        if Rec.Type = Rec.Type::"Price.List.Activate" then
            Activate(Rec)
        else
            Upsert(Rec);
    end;

    /// <summary>Rejects malformed requests before any write or native conversion.</summary>
    procedure ValidateRequest(var Argument: Record "Message Argument ori"; Activating: Boolean): Boolean
    var
        Request: JsonObject;
        Line: JsonObject;
        Token: JsonToken;
        LineToken: JsonToken;
        Lines: JsonArray;
        LineNumbers: List of [Integer];
        LineNo: Integer;
        PriceType: Text;
    begin
        Request := Argument.GetRequestJson();
        if Activating then begin
            if not CheckKeys(Argument, Request, 'code') then
                exit(false);
        end else
            if not CheckKeys(Argument, Request, 'code,priceType,sourceType,sourceNo,description,currencyCode,startingDate,endingDate,lines,stagingId,output') then
                exit(false);
        if not CheckText(Argument, Request, 'code', 20, true) then
            exit(false);
        if Activating then
            exit(true);
        if not CheckText(Argument, Request, 'priceType', 10, true) then
            exit(false);
        PriceType := TextValue(Request, 'priceType');
        if not (PriceType in ['Sales', 'Purchase']) then
            exit(Refuse(Argument, 'priceType'));
        if not CheckText(Argument, Request, 'sourceType', 20, false) then
            exit(false);
        if Request.Contains('sourceType') then
            if ((PriceType = 'Sales') and not (TextValue(Request, 'sourceType') in ['All Customers', 'Customer'])) or
               ((PriceType = 'Purchase') and not (TextValue(Request, 'sourceType') in ['All Vendors', 'Vendor'])) then
                exit(Refuse(Argument, 'sourceType'));
        if not CheckText(Argument, Request, 'sourceNo', 20, false) then
            exit(false);
        if not CheckText(Argument, Request, 'description', 250, false) then
            exit(false);
        if not CheckText(Argument, Request, 'currencyCode', 10, false) then
            exit(false);
        if not CheckDate(Argument, Request, 'startingDate') then
            exit(false);
        if not CheckDate(Argument, Request, 'endingDate') then
            exit(false);
        if not Staged.ReadRequest(Request, Argument) then
            exit(false);
        if Staged.HasStagedInput() then
            exit(true);
        if not Request.Get('lines', Token) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidRequestLbl, 'lines'), 'lines', '', '', LinesNextLbl);
            exit(false);
        end;
        if not Token.IsArray() then
            exit(Refuse(Argument, 'lines'));
        Lines := Token.AsArray();
        if (Lines.Count() = 0) or (Lines.Count() > 200) then
            exit(Refuse(Argument, 'lines (1..200)'));
        foreach LineToken in Lines do begin
            if not LineToken.IsObject() then
                exit(Refuse(Argument, 'lines[]'));
            Line := LineToken.AsObject();
            if not CheckKeys(Argument, Line, 'lineNo,assetType,productNo,unitOfMeasureCode,minimumQuantity,unitPrice,lineDiscountPercent,startingDate,endingDate') then
                exit(false);
            if not CheckNumber(Argument, Line, 'lineNo', true, 1, 2147483647, true) then
                exit(false);
            LineNo := NumberValue(Line, 'lineNo');
            if LineNumbers.Contains(LineNo) then
                exit(Refuse(Argument, 'lineNo (duplicate)'));
            LineNumbers.Add(LineNo);
            if not CheckText(Argument, Line, 'assetType', 30, false) then
                exit(false);
            if Line.Contains('assetType') then
                if not IsAcceptedAssetType(TextValue(Line, 'assetType')) then
                    exit(Refuse(Argument, 'assetType'));
            if not CheckText(Argument, Line, 'productNo', 20, true) then
                exit(false);
            if not CheckText(Argument, Line, 'unitOfMeasureCode', 10, false) then
                exit(false);
            if not CheckNumber(Argument, Line, 'minimumQuantity', false, 0, 999999999999.0, false) then
                exit(false);
            if not CheckNumber(Argument, Line, 'unitPrice', false, 0, 999999999999.0, false) then
                exit(false);
            if not CheckNumber(Argument, Line, 'lineDiscountPercent', false, 0, 100, false) then
                exit(false);
            if not CheckDate(Argument, Line, 'startingDate') then
                exit(false);
            if not CheckDate(Argument, Line, 'endingDate') then
                exit(false);
        end;
        exit(true);
    end;

    local procedure Upsert(var Argument: Record "Message Argument ori")
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Request: JsonObject;
        Response: JsonObject;
        Lines: JsonArray;
        WrittenLines: JsonArray;
        Token: JsonToken;
        Created: Boolean;
        ListCode: Code[20];
        PriceType: Enum "Price Type";
    begin
        Request := Argument.GetRequestJson();
        ListCode := CopyStr(TextValue(Request, 'code'), 1, MaxStrLen(ListCode));
        Header.LockTable();
        Line.LockTable();
        Created := not Header.Get(ListCode);
        if not Created then
            if Header.Status <> Header.Status::Draft then begin
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(DraftRequiredLbl, ListCode), 'code', ListCode, 'Draft', DraftNextLbl);
                exit;
            end;
        if TextValue(Request, 'priceType') = 'Sales' then
            PriceType := PriceType::Sale
        else
            PriceType := PriceType::Purchase;
        if not Created then
            if Header."Price Type" <> PriceType then begin
                Refuse(Argument, 'priceType (existing list)');
                exit;
            end;
        if not CheckSource(Argument, Header, Created, PriceType) then
            exit;
        if Staged.HasStagedInput() then begin
            if not Staged.CheckRecords(ListCode, PriceType, Argument) then
                exit;
        end else begin
            Request.Get('lines', Token);
            Lines := Token.AsArray();
            if not CheckProducts(Argument, ListCode, Lines) then
                exit;
        end;
        if Created then begin
            Header.Init();
            Header."Price Type" := PriceType;
            // Assigned, not validated: Code validation tests GetNoSeries() while Source Group is still All (blank series).
            // BC 28.0 No. Series TestManual('') fails with "The No. Series does not exist"; later versions skip it.
            Header.Code := ListCode;
            if PriceType = PriceType::Sale then
                Header.Validate("Source Type", "Price Source Type"::"All Customers")
            else
                Header.Validate("Source Type", "Price Source Type"::"All Vendors");
            Header.Validate("Amount Type", "Price Amount Type"::Any);
            Header.Validate("Allow Updating Defaults", true);
            Header.Insert(true);
        end;
        if Request.Contains('sourceType') then
            Header.Validate("Source Type", RequestedSourceType(Request, Header."Source Type"));
        if Request.Contains('sourceNo') then
            Header.Validate("Source No.", CopyStr(TextValue(Request, 'sourceNo'), 1, MaxStrLen(Header."Source No.")));
        if Request.Contains('description') then
            Header.Validate(Description, CopyStr(TextValue(Request, 'description'), 1, MaxStrLen(Header.Description)));
        if Request.Contains('currencyCode') then
            Header.Validate("Currency Code", CopyStr(TextValue(Request, 'currencyCode'), 1, MaxStrLen(Header."Currency Code")));
        if Request.Contains('startingDate') then
            Header.Validate("Starting Date", DateValue(Request, 'startingDate'));
        if Request.Contains('endingDate') then
            Header.Validate("Ending Date", DateValue(Request, 'endingDate'));
        Header.Modify(true);
        if Staged.HasStagedInput() then
            WrittenLines := Staged.WriteLines(Header, Argument)
        else
            foreach Token in Lines do
                UpsertLine(Header, Token.AsObject(), WrittenLines);
        Response.Add('status', 'Success');
        Response.Add('priceListCode', Header.Code);
        Response.Add('created', Created);
        Response.Add('priceType', TextValue(Request, 'priceType'));
        Response.Add('priceListStatus', 'Draft');
        Response.Add('linesWritten', WrittenLines.Count());
        Staged.AddOutput(WrittenLines, Response);
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Refuses an unknown source number. Business Central clears such a number and then reports it as missing, or keeps the list without its source.</summary>
    local procedure CheckSource(var Argument: Record "Message Argument ori"; Header: Record "Price List Header"; Created: Boolean; PriceType: Enum "Price Type"): Boolean
    var
        TempPriceSource: Record "Price Source" temporary;
        Request: JsonObject;
        SourceNo: Code[20];
        SourceType: Enum "Price Source Type";
    begin
        Request := Argument.GetRequestJson();
        SourceNo := CopyStr(TextValue(Request, 'sourceNo'), 1, MaxStrLen(SourceNo));
        // Omitted or blank: native behavior.
        if SourceNo = '' then
            exit(true);
        if Created then begin
            TempPriceSource."Price Type" := PriceType;
            if PriceType = PriceType::Sale then
                SourceType := SourceType::"All Customers"
            else
                SourceType := SourceType::"All Vendors";
        end else begin
            Header.CopyTo(TempPriceSource);
            SourceType := Header."Source Type";
        end;
        SourceType := RequestedSourceType(Request, SourceType);
        // Business Central does not look up an unchanged source again.
        if not Created and (SourceType = Header."Source Type") and (SourceNo = Header."Source No.") then
            exit(true);
        if SourceType <> TempPriceSource."Source Type" then
            TempPriceSource.Validate("Source Type", SourceType);
        if not TempPriceSource.IsSourceNoAllowed() then
            exit(true);
        TempPriceSource.Validate("Source No.", SourceNo);
        if TempPriceSource."Source No." <> '' then
            exit(true);
        CheckSourceReadable(SourceType);
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingSourceLbl, SourceType, TextValue(Request, 'sourceNo')), 'sourceNo', CopyStr(TextValue(Request, 'sourceNo'), 1, 250), '', StrSubstNo(MissingSourceNextLbl, SourceType));
        exit(false);
    end;

    /// <summary>Raises the native error when the caller cannot read the source table. Get answers false for an unknown number without testing that right.</summary>
    local procedure CheckSourceReadable(SourceType: Enum "Price Source Type")
    var
        SourceRef: RecordRef;
        TableNo: Integer;
    begin
        case SourceType of
            SourceType::Customer:
                TableNo := Database::Customer;
            SourceType::"Customer Price Group":
                TableNo := Database::"Customer Price Group";
            SourceType::"Customer Disc. Group":
                TableNo := Database::"Customer Discount Group";
            SourceType::Vendor:
                TableNo := Database::Vendor;
            SourceType::Campaign:
                TableNo := Database::Campaign;
            SourceType::Contact:
                TableNo := Database::Contact;
            SourceType::Job:
                TableNo := Database::Job;
            SourceType::"Job Task":
                TableNo := Database::"Job Task";
            else
                exit;
        end;
        SourceRef.Open(TableNo);
        if SourceRef.IsEmpty() then;
    end;

    local procedure RequestedSourceType(Request: JsonObject; CurrentSourceType: Enum "Price Source Type"): Enum "Price Source Type"
    begin
        case TextValue(Request, 'sourceType') of
            'All Customers':
                exit("Price Source Type"::"All Customers");
            'Customer':
                exit("Price Source Type"::Customer);
            'All Vendors':
                exit("Price Source Type"::"All Vendors");
            'Vendor':
                exit("Price Source Type"::Vendor);
        end;
        exit(CurrentSourceType);
    end;

    /// <summary>Refuses the first line whose product number is unknown. Business Central clears such a number and then reports it as missing.</summary>
    local procedure CheckProducts(var Argument: Record "Message Argument ori"; ListCode: Code[20]; Lines: JsonArray): Boolean
    var
        Line: Record "Price List Line";
        Request: JsonObject;
        Token: JsonToken;
        AssetType: Enum "Price Asset Type";
        LineNo: Integer;
        ProductNo: Text;
        Created: Boolean;
    begin
        foreach Token in Lines do begin
            Request := Token.AsObject();
            LineNo := NumberValue(Request, 'lineNo');
            ProductNo := TextValue(Request, 'productNo');
            Created := not Line.Get(ListCode, LineNo);
            if Created then
                Line.Init();
            AssetType := RequestedAssetType(TextValue(Request, 'assetType'), Line."Asset Type");
            // Same condition as UpsertLine: an unchanged product is not validated again.
            if Created or (AssetType <> Line."Asset Type") or (Line."Product No." <> UpperCase(ProductNo)) then
                if not ProductExists(AssetType, CopyStr(ProductNo, 1, MaxStrLen(Line."Product No."))) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingProductLbl, Format(LineNo, 0, 9), AssetType, ProductNo), 'productNo', CopyStr(ProductNo, 1, 250), '', StrSubstNo(MissingProductNextLbl, AssetType));
                    exit(false);
                end;
        end;
        exit(true);
    end;

    /// <summary>Whether a product number exists for its type.</summary>
    /// <param name="AssetType">The product type.</param>
    /// <param name="ProductNo">The product number.</param>
    /// <returns>True when it exists, or when the type is one that a request cannot name.</returns>
    procedure ProductExists(AssetType: Enum "Price Asset Type"; ProductNo: Code[20]): Boolean
    var
        GLAccount: Record "G/L Account";
        Item: Record Item;
        ItemDiscountGroup: Record "Item Discount Group";
        Resource: Record Resource;
        ResourceGroup: Record "Resource Group";
    begin
        case AssetType of
            AssetType::Item:
                begin
                    Item.SetLoadFields("No.");
                    exit(Item.Get(ProductNo));
                end;
            AssetType::Resource:
                begin
                    Resource.SetLoadFields("No.");
                    exit(Resource.Get(ProductNo));
                end;
            AssetType::"Resource Group":
                begin
                    ResourceGroup.SetLoadFields("No.");
                    exit(ResourceGroup.Get(ProductNo));
                end;
            AssetType::"Item Discount Group":
                begin
                    ItemDiscountGroup.SetLoadFields(Code);
                    exit(ItemDiscountGroup.Get(ProductNo));
                end;
            AssetType::"G/L Account":
                begin
                    GLAccount.SetLoadFields("No.");
                    exit(GLAccount.Get(ProductNo));
                end;
        end;
        // An existing line can have a type that the request cannot name; its native validation decides.
        exit(true);
    end;

    /// <summary>Whether a request may send this product type name, written exactly like this.</summary>
    /// <param name="TypeName">The name in the request.</param>
    /// <returns>True for the five accepted names.</returns>
    procedure IsAcceptedAssetType(TypeName: Text): Boolean
    begin
        exit(TypeName in ['Item', 'Resource', 'Resource Group', 'Item Discount Group', 'G/L Account']);
    end;

    /// <summary>The product type that a request names.</summary>
    /// <param name="TypeName">The name in the request; empty when the request sends none.</param>
    /// <param name="CurrentAssetType">The type of the line.</param>
    /// <returns>The named type, otherwise the type of the line.</returns>
    procedure RequestedAssetType(TypeName: Text; CurrentAssetType: Enum "Price Asset Type"): Enum "Price Asset Type"
    begin
        case TypeName of
            'Item':
                exit("Price Asset Type"::Item);
            'Resource':
                exit("Price Asset Type"::Resource);
            'Resource Group':
                exit("Price Asset Type"::"Resource Group");
            'Item Discount Group':
                exit("Price Asset Type"::"Item Discount Group");
            'G/L Account':
                exit("Price Asset Type"::"G/L Account");
        end;
        exit(CurrentAssetType);
    end;

    /// <summary>Reads a line of the list, or initializes a new one from the header.</summary>
    /// <param name="Header">The price list.</param>
    /// <param name="LineNo">The line number.</param>
    /// <param name="Line">Receives the line.</param>
    /// <returns>True when the line is new.</returns>
    procedure FindOrInitLine(Header: Record "Price List Header"; LineNo: Integer; var Line: Record "Price List Line"): Boolean
    begin
        if Line.Get(Header.Code, LineNo) then
            exit(false);
        Line.Init();
        Line."Price List Code" := Header.Code;
        Line."Line No." := LineNo;
        Line.CopyFrom(Header, true);
        exit(true);
    end;

    /// <summary>Whether the lines come from a staged file.</summary>
    /// <returns>True when the request sends stagingId.</returns>
    procedure HasStagedInput(): Boolean
    begin
        exit(Staged.HasStagedInput());
    end;

    local procedure UpsertLine(Header: Record "Price List Header"; Request: JsonObject; var WrittenLines: JsonArray)
    var
        Line: Record "Price List Line";
        Created: Boolean;
        AssetType: Enum "Price Asset Type";
    begin
        Created := FindOrInitLine(Header, NumberValue(Request, 'lineNo'), Line);
        AssetType := RequestedAssetType(TextValue(Request, 'assetType'), Line."Asset Type");
        if AssetType <> Line."Asset Type" then
            Line.Validate("Asset Type", AssetType);
        if Created or (Line."Product No." <> UpperCase(TextValue(Request, 'productNo'))) then
            Line.Validate("Product No.", CopyStr(TextValue(Request, 'productNo'), 1, MaxStrLen(Line."Product No.")));
        if Request.Contains('unitOfMeasureCode') then
            Line.Validate("Unit of Measure Code", CopyStr(TextValue(Request, 'unitOfMeasureCode'), 1, MaxStrLen(Line."Unit of Measure Code")));
        if Request.Contains('minimumQuantity') then
            Line.Validate("Minimum Quantity", NumberValue(Request, 'minimumQuantity'));
        if Request.Contains('startingDate') then
            Line.Validate("Starting Date", DateValue(Request, 'startingDate'));
        if Request.Contains('endingDate') then
            Line.Validate("Ending Date", DateValue(Request, 'endingDate'));
        if Request.Contains('unitPrice') then
            if Header."Price Type" = Header."Price Type"::Sale then
                Line.Validate("Unit Price", NumberValue(Request, 'unitPrice'))
            else
                Line.Validate("Direct Unit Cost", NumberValue(Request, 'unitPrice'));
        if Request.Contains('lineDiscountPercent') then
            Line.Validate("Line Discount %", NumberValue(Request, 'lineDiscountPercent'));
        if Created then
            Line.Insert(true)
        else
            Line.Modify(true);
        Staged.AddWrittenLine(WrittenLines, Line."Line No.", Created);
    end;

    local procedure Activate(var Argument: Record "Message Argument ori")
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        TempDuplicate: Record "Duplicate Price Line" temporary;
        Management: Codeunit "Price List Management";
        Response: JsonObject;
        ListCode: Code[20];
        LineCount: Integer;
    begin
        ListCode := CopyStr(TextValue(Argument.GetRequestJson(), 'code'), 1, MaxStrLen(ListCode));
        Header.LockTable();
        Line.LockTable();
        if not Header.Get(ListCode) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingListLbl, ListCode), 'code', ListCode, '', MissingNextLbl);
            exit;
        end;
        if Header.Status <> Header.Status::Draft then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(DraftRequiredLbl, ListCode), 'code', ListCode, 'Draft', DraftNextLbl);
            exit;
        end;
        Line.SetRange("Price List Code", Header.Code);
        LineCount := Line.Count();
        if LineCount = 0 then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, EmptyListLbl, 'code', ListCode, '', EmptyNextLbl);
            exit;
        end;
        Management.VerifyLines(Line);
        if Management.FindDuplicatePrices(Header, Line, true, TempDuplicate) then begin
            RespondDuplicates(Argument, Header.Code, TempDuplicate);
            exit;
        end;
        if Management.FindDuplicatePrices(Header, Line, false, TempDuplicate) then begin
            RespondDuplicates(Argument, Header.Code, TempDuplicate);
            exit;
        end;
        // Native status validation verifies the source, verifies every line and synchronizes line statuses.
        Header.Validate(Status, Header.Status::Active);
        Header.TestField(Status, Header.Status::Active);
        Header.Modify(true);
        Response.Add('status', 'Success');
        Response.Add('priceListCode', Header.Code);
        Response.Add('priceListStatus', 'Active');
        Response.Add('linesActivated', LineCount);
        Argument.SetResponseJson(Response);
    end;

    local procedure RespondDuplicates(var Argument: Record "Message Argument ori"; ListCode: Code[20]; var TempDuplicate: Record "Duplicate Price Line" temporary)
    var
        Response: JsonObject;
        Conflict: JsonObject;
        Conflicts: JsonArray;
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(DuplicateLbl, ListCode), 'code', ListCode, '', DuplicateNextLbl);
        Response := Argument.GetResponseJson();
        if TempDuplicate.FindSet() then
            repeat
                Clear(Conflict);
                Conflict.Add('code', TempDuplicate."Price List Code");
                Conflict.Add('lineNo', TempDuplicate."Price List Line No.");
                Conflicts.Add(Conflict);
            until TempDuplicate.Next() = 0;
        Response.Add('conflicts', Conflicts);
        Argument.SetResponseJson(Response);
    end;

    local procedure CheckKeys(var Argument: Record "Message Argument ori"; Request: JsonObject; Allowed: Text): Boolean
    var
        ParameterName: Text;
    begin
        foreach ParameterName in Request.Keys() do
            if not (',' + Allowed + ',').Contains(',' + ParameterName + ',') then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, StrSubstNo(InvalidRequestLbl, ParameterName), CopyStr(ParameterName, 1, 250), '', '', StrSubstNo(CorrectRequestLbl, ParameterName));
                exit(false);
            end;
        exit(true);
    end;

    local procedure CheckText(var Argument: Record "Message Argument ori"; Request: JsonObject; ParameterName: Text; MaxLength: Integer; Required: Boolean): Boolean
    var
        Token: JsonToken;
        Raw: Text;
    begin
        if not Request.Get(ParameterName, Token) then
            if Required then
                exit(Refuse(Argument, ParameterName))
            else
                exit(true);
        Token.WriteTo(Raw);
        if not Raw.StartsWith('"') then
            exit(Refuse(Argument, ParameterName));
        if (StrLen(Token.AsValue().AsText()) > MaxLength) or (Required and (DelChr(Token.AsValue().AsText(), '=', ' ') = '')) then
            exit(Refuse(Argument, ParameterName));
        exit(true);
    end;

    local procedure CheckNumber(var Argument: Record "Message Argument ori"; Request: JsonObject; ParameterName: Text; Required: Boolean; Minimum: Decimal; Maximum: Decimal; Whole: Boolean): Boolean
    var
        Token: JsonToken;
        Raw: Text;
        Value: Decimal;
    begin
        if not Request.Get(ParameterName, Token) then
            if Required then
                exit(Refuse(Argument, ParameterName))
            else
                exit(true);
        Token.WriteTo(Raw);
        if Raw.StartsWith('"') or not Evaluate(Value, Raw, 9) then
            exit(Refuse(Argument, ParameterName));
        if (Value < Minimum) or (Value > Maximum) or (Whole and (Value <> Round(Value, 1))) then
            exit(Refuse(Argument, ParameterName));
        exit(true);
    end;

    local procedure CheckDate(var Argument: Record "Message Argument ori"; Request: JsonObject; ParameterName: Text): Boolean
    var
        Token: JsonToken;
        Value: Date;
        Raw: Text;
    begin
        if not Request.Contains(ParameterName) then
            exit(true);
        if not CheckText(Argument, Request, ParameterName, 10, true) then
            exit(false);
        Request.Get(ParameterName, Token);
        Raw := Token.AsValue().AsText();
        if (StrLen(Raw) <> 10) or not Evaluate(Value, Raw, 9) then
            exit(Refuse(Argument, ParameterName));
        exit(true);
    end;

    local procedure TextValue(Request: JsonObject; ParameterName: Text): Text
    var
        Token: JsonToken;
    begin
        if Request.Get(ParameterName, Token) then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure NumberValue(Request: JsonObject; ParameterName: Text): Decimal
    var
        Token: JsonToken;
    begin
        if Request.Get(ParameterName, Token) then
            exit(Token.AsValue().AsDecimal());
        exit(0);
    end;

    local procedure DateValue(Request: JsonObject; ParameterName: Text): Date
    var
        Value: Date;
    begin
        Evaluate(Value, TextValue(Request, ParameterName), 9);
        exit(Value);
    end;

    local procedure Refuse(var Argument: Record "Message Argument ori"; Parameter: Text): Boolean
    begin
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidRequestLbl, Parameter), CopyStr(Parameter, 1, 250), '', '', StrSubstNo(CorrectRequestLbl, Parameter));
        exit(false);
    end;
}
