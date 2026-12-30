namespace Origo.Bifrost.Inventory;

using Microsoft.Pricing.PriceList;
using Origo.Bifrost;

/// <summary>Shared bilingual discovery, contracts and execution boundary for price-list maintenance.</summary>
codeunit 10076983 "Price List Contract ori"
{
    Access = Internal;

    var
        Activating: Boolean;
        SetDescriptionLbl: Label 'Creates or updates a Draft sales or purchase price list and its numbered lines.', Comment = 'is-IS=Stofnar eða uppfærir sölu- eða innkaupaverðlista í Drögum og númeraðar línur hans. (verðlisti, söluverð, afslættir).';
        ActivateDescriptionLbl: Label 'Verifies a Draft price list, refuses conflicting lines and activates the list.', Comment = 'is-IS=Yfirfer verðlista í Drögum, hafnar línum sem stangast á og virkjar listann. (virkja verðlista, yfirfara verð, tvítekin verð).';
        SetKeywordsLbl: Label 'price list, sales prices, purchase prices, discounts', Comment = 'is-IS=verðlisti,söluverð,innkaupaverð,afslættir';
        ActivateKeywordsLbl: Label 'activate price list, verify prices, duplicate prices', Comment = 'is-IS=virkja verðlista,yfirfara verð,tvítekin verð';
        SelectionLbl: Label 'Selects one price list by data.code. Subjects and table views are not supported.', Comment = 'is-IS=Velur einn verðlista með data.code. Subject og töflusýn eru ekki studd.';
        SetNotesLbl: Label 'Send code, priceType (Sales or Purchase), and the lines in exactly one of lines (1..200) and stagingId (a staged file, no fixed limit). In lines, each line needs a unique positive integer lineNo and productNo. New lines default to Item; assetType also accepts Resource, Resource Group, Item Discount Group or G/L Account. Optional line fields: unitOfMeasureCode, minimumQuantity, unitPrice, lineDiscountPercent, startingDate and endingDate. unitPrice updates Unit Price for Sales and Direct Unit Cost for Purchase. Numbers must be JSON numbers; dates use yyyy-mm-dd. Omitted fields and omitted lines are preserved; no line is deleted. Only Draft lists can be changed; the existing priceType cannot change. New lists default to All Customers or All Vendors; sourceType can instead be Customer or Vendor with sourceNo. Header fields description, currencyCode and dates are optional and native header-default rules apply. Native validation runs for every change. An unknown key, oversized text, duplicate lineNo or invalid scalar is refused. A normal failed native operation rolls back the entire call. With Omit Commit, the caller owns the transaction and must roll it back on an error.', Locked = true;
        ActivateNotesLbl: Label 'Send only code. The list must be Draft and contain at least one line. Native Price List Management verifies all lines and checks duplicate prices inside the list and against other lists before the native status validation activates the header and lines. A conflict answers PreconditionFailed with conflicts[] containing the price-list code and lineNo of each conflicting line. No duplicate is removed or resolved automatically. Activation changes prices used by subsequent price calculations; it does not post or rewrite existing documents. With Omit Commit, the caller owns the transaction and must roll it back on an error.', Comment = 'is-IS=Sendu aðeins code. Listinn verður að vera í Drögum og hafa að minnsta kosti eina línu. Hefðbundin verðlistastjórnun yfirfer allar línur og leitar að tvíteknum verðum innan listans og gagnvart öðrum listum áður en hefðbundin stöðusannprófun virkjar haus og línur. Árekstur svarar PreconditionFailed með conflicts[] sem inniheldur verðlistakóða og lineNo hverrar línu sem stangast á. Engin tvítekning er fjarlægð eða leyst sjálfkrafa. Virkjun breytir verðum sem síðari verðútreikningar nota; hún bókar ekki eða endurskrifar skjöl sem eru til. Með Omit Commit ber kallandi ábyrgð á færslunni og verður að bakfæra hana við villu.';
        CodeParameterLbl: Label 'The price-list code, non-empty text of at most 20 characters.', Comment = 'is-IS=Verðlistakóði sem er ekki tómur og er að hámarki 20 stafir.';
        PriceTypeParameterLbl: Label 'Sales or Purchase. Must match an existing list.', Comment = 'is-IS=Sales eða Purchase. Verður að samsvara lista sem er til.';
        SourceTypeParameterLbl: Label 'All Customers or Customer for Sales; All Vendors or Vendor for Purchase.', Comment = 'is-IS=All Customers eða Customer fyrir Sales; All Vendors eða Vendor fyrir Purchase.';
        SourceNoParameterLbl: Label 'Customer or vendor number for the selected sourceType, at most 20 characters.', Comment = 'is-IS=Viðskiptamanns- eða lánardrottinsnúmer fyrir valið sourceType, að hámarki 20 stafir.';
        DescriptionParameterLbl: Label 'Price-list description, at most 250 characters.', Comment = 'is-IS=Lýsing verðlista, að hámarki 250 stafir.';
        CurrencyParameterLbl: Label 'Native currency code, at most 10 characters; empty means local currency.', Comment = 'is-IS=Hefðbundinn gjaldmiðilskóði, að hámarki 10 stafir; tómt merkir staðbundinn gjaldmiðil.';
        DateParameterLbl: Label 'Default validity date in yyyy-mm-dd format.', Comment = 'is-IS=Sjálfgefin gildisdagsetning á sniðinu yyyy-mm-dd.';
        LineNumberLbl: Label 'Unique positive integer line number within the list. Existing line numbers are updated.', Comment = 'is-IS=Einkvætt jákvætt heiltölulínunúmer innan listans. Línunúmer sem eru til eru uppfærð.';
        ProductNumberLbl: Label 'Native product number, non-empty text of at most 20 characters.', Comment = 'is-IS=Hefðbundið vörunúmer sem er ekki tómt og er að hámarki 20 stafir.';
        AssetTypeLbl: Label 'Item (default for new lines), Resource, Resource Group, Item Discount Group or G/L Account.', Comment = 'is-IS=Item (sjálfgefið fyrir nýjar línur), Resource, Resource Group, Item Discount Group eða G/L Account.';
        UnitLbl: Label 'Native unit of measure code, at most 10 characters.', Comment = 'is-IS=Hefðbundinn mælieiningarkóði, að hámarki 10 stafir.';
        NonnegativeNumberLbl: Label 'Nonnegative JSON number. Omitted values are preserved on an unchanged product.', Comment = 'is-IS=JSON-tala sem er ekki neikvæð. Gildi sem er sleppt haldast ef varan er óbreytt.';
        UnitPriceLbl: Label 'Nonnegative JSON number; Unit Price for Sales, Direct Unit Cost for Purchase.', Comment = 'is-IS=JSON-tala sem er ekki neikvæð; einingarverð fyrir Sales, beinn einingarkostnaður fyrir Purchase.';
        DiscountLbl: Label 'JSON number from 0 through 100 for the line discount percentage.', Comment = 'is-IS=JSON-tala frá 0 til 100 fyrir línuafsláttarprósentu.';
        LinesParameterLbl: Label 'Send exactly one of lines and stagingId. 1..200 objects: required lineNo (unique positive integer) and productNo (text up to 20 characters); optional assetType, unitOfMeasureCode, minimumQuantity, unitPrice, lineDiscountPercent (0..100), startingDate and endingDate. See notes for native field mapping and defaults.', Locked = true;
        LineCountLbl: Label 'The number of lines.', Locked = true;
        StagedParameterLbl: Label ' LineNo_ (a whole number from 1, unique in the file) and ProductNo_ are required in every record, also for a line that exists. LineNo_ selects the line to add or change. AssetType accepts Item, Resource, Resource Group, Item Discount Group and G/L Account. A record may not send %1: the parameters of the request set the price list. It may not send %2: these are other names for ProductNo_, VariantCode and UnitofMeasureCode. DirectUnitCost and UnitCost are refused in a Sales list, UnitPrice in a Purchase list.', Comment = '%1 = the fields of the price list, %2 = the fields that are a second name', Locked = true;
        OutputParameterLbl: Label 'inline (default): the answer holds the number of written lines. staged: the answer also holds staged and the stagingId of a new staged JSON file, price-list-lines.json, with one object {"lineNo":10000,"created":true} for each written line in the order of the input; created is false for a changed line. Works with lines and stagingId.', Locked = true;
        StagedResponseLbl: Label 'output staged: true.', Locked = true;
        StagingIdResponseLbl: Label 'output staged: the SystemId of the new staged JSON file with one object for each written line, a lowercase GUID without braces. It is not the stagingId of the request; that file is gone.', Locked = true;
        StagedNotesLbl: Label ' With stagingId: a record that repeats the product of an existing line does not reset the line. A value that a record does not send is kept, except where Business Central changes it when it validates another value that the record sends. When the product changes, Business Central sets its unit, variant and description again. All problems in all records are answered together before anything is written.', Locked = true;
        StagedExampleLbl: Label 'Write the lines of a staged file with [{"fields":{"LineNo_":10000,"ProductNo_":"1000","VariantCode":"RED","UnitPrice":25}}]; use the stagingId you got when you staged it', Locked = true;
        StageRelatedLbl: Label 'Stage the JSON text of the records (text, output staged) to get a stagingId.', Locked = true;
        RecordWhenLbl: Label 'A staged record has no LineNo_ or ProductNo_, a line number below 1 or used by an earlier record, a product type that is not accepted, a negative quantity or price, a discount outside 0 to 100, or a field that a record may not send. The parameter is stagingId[n].fields.<jsonName>.', Locked = true;
        RecordFixLbl: Label 'Correct the record that the parameter names, stage the file again and send the new stagingId.', Locked = true;
        NoLinesWhenLbl: Label 'The request has neither lines nor stagingId. The parameter is lines.', Locked = true;
        NoLinesFixLbl: Label 'Send 1 to 200 lines in lines, or stage a file with the lines and send its stagingId.', Locked = true;
        SetChangesLbl: Label 'Creates or updates Draft price-list headers and numbered lines using native validation; does not activate, delete or post.', Comment = 'is-IS=Stofnar eða uppfærir verðlistahausa í Drögum og númeraðar línur með hefðbundinni sannprófun; virkjar ekki, eyðir ekki eða bókar.';
        ActivateChangesLbl: Label 'Activates one verified Draft price list and its lines using native status validation; changes subsequent price calculations without posting or deleting.', Comment = 'is-IS=Virkjar einn yfirfarinn verðlista í Drögum og línur hans með hefðbundinni stöðusannprófun; breytir síðari verðútreikningum án bókunar eða eyðingar.';
        PreconditionsLbl: Label 'The caller needs write permission on both Price List Header and Price List Line.', Locked = true;
        ErrorWhenLbl: Label 'The request is malformed, the list is missing or not Draft, lines conflict, permissions prevent the operation, or native validation fails.', Locked = true;
        FeaturePreconditionLbl: Label 'The Business Central feature "New sales pricing experience" must be enabled in Feature Management and its data update finished. Until then Business Central does not use price lists, and the call answers PreconditionFailed without writing anything.', Locked = true;
        FeatureFixLbl: Label 'Ask an administrator to turn on the feature on the Feature Management page and to finish its data update, then retry. The feature cannot be turned off again.', Locked = true;
        ErrorFixLbl: Label 'Use the returned parameter and nextStep to correct the request or review the list on the Price Lists page before retrying.', Comment = 'is-IS=Notaðu færibreytuna og nextStep í svarinu til að leiðrétta beiðnina eða yfirfarðu listann á síðunni Verðlistar áður en reynt er aftur.';
        SourceWhenLbl: Label 'sourceNo does not exist for the source type of the list. The type is sourceType, otherwise the type of the existing list. The error names the type and the number, and nothing is written.', Locked = true;
        SourceFixLbl: Label 'Send in sourceNo a number that exists for the source type, or send the correct sourceType.', Locked = true;
        ProductWhenLbl: Label 'A line has a productNo that does not exist for its product type. The type is assetType, otherwise the type of the existing line, otherwise Item. The error names the line and the type, and nothing is written.', Locked = true;
        ProductFixLbl: Label 'Send in productNo a number that exists for the product type, or send the correct assetType.', Locked = true;
        PermissionErrLbl: Label 'Write permission is required on Price List Header and Price List Line.', Comment = 'is-IS=Skrifheimild þarf á verðlistahausa og verðlistalínur.';
        PermissionNextLbl: Label 'Ask an administrator for the Bifrost Full Access permission set and native permission to maintain price lists.', Comment = 'is-IS=Biddu kerfisstjóra um fullan aðgang Bifröst og hefðbundna heimild til að viðhalda verðlistum.';
        NativeNextLbl: Label 'Correct the native validation error on the Price Lists page or in the request, then retry. A normal failed call rolls back; an Omit Commit caller must roll back its transaction.', Comment = 'is-IS=Leiðréttu hefðbundna sannprófunarvilluna á síðunni Verðlistar eða í beiðninni og reyndu aftur. Venjulegt misheppnað kall bakfærir; kallandi með Omit Commit verður að bakfæra sína færslu.';
        SubjectErrLbl: Label 'Price-list messages select only by data.code.', Comment = 'is-IS=Verðlistaskilaboð velja aðeins með data.code.';
        SubjectNextLbl: Label 'Remove the subject and use data.code for one price list.', Comment = 'is-IS=Fjarlægðu subject og notaðu data.code fyrir einn verðlista.';

    /// <summary>Selects the contract for Set or Activate.</summary>
    procedure Configure(IsActivation: Boolean)
    begin
        Activating := IsActivation;
    end;

    /// <summary>Checks the company domain and both native table permissions.</summary>
    procedure IsEnabled(): Boolean
    var
        Setup: Record "Inventory Setup ori";
    begin
        exit(Setup.IsDomainEnabled("Inventory Domain ori"::ItemPrice) and HasNativePermission());
    end;

    local procedure HasNativePermission(): Boolean
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
    begin
        exit(Header.WritePermission() and Line.WritePermission());
    end;

    /// <summary>Returns localized discovery text.</summary>
    procedure GetDescription(): Text[250]
    begin
        if Activating then
            exit(ActivateDescriptionLbl);
        exit(SetDescriptionLbl);
    end;

    /// <summary>Returns localized discovery keywords.</summary>
    procedure GetKeywords(): Text
    begin
        if Activating then
            exit(ActivateKeywordsLbl);
        exit(SetKeywordsLbl);
    end;

    /// <summary>Explains the single-list selector.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Declares the supported envelope.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Clear(Envelope);
        Envelope.ReadFrom('{"subject":{"use":"notUsed"},"dataRequired":true,"version":"1.0","contentType":"text/json"}');
        exit(true);
    end;

    /// <summary>Declares the only supported target.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Target);
        Target.Add(Contract.TargetEntry('data.code', 'string', CodeParameterLbl));
        exit(true);
    end;

    /// <summary>Declares supported request keys.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        LineParameter: JsonObject;
        Children: JsonArray;
    begin
        Clear(Parameters);
        Parameters.Add(Contract.Parameter('code', 'string', true, CodeParameterLbl));
        if not Activating then begin
            Parameters.Add(Contract.Parameter('priceType', 'string', true, PriceTypeParameterLbl));
            Parameters.Add(Contract.Parameter('sourceType', 'string', false, SourceTypeParameterLbl));
            Parameters.Add(Contract.Parameter('sourceNo', 'string', false, SourceNoParameterLbl));
            Parameters.Add(Contract.Parameter('description', 'string', false, DescriptionParameterLbl));
            Parameters.Add(Contract.Parameter('currencyCode', 'string', false, CurrencyParameterLbl));
            Parameters.Add(Contract.Parameter('startingDate', 'string', false, DateParameterLbl));
            Parameters.Add(Contract.Parameter('endingDate', 'string', false, DateParameterLbl));
            Children.Add(Contract.Parameter('lineNo', 'integer', true, LineNumberLbl));
            Children.Add(Contract.Parameter('productNo', 'string', true, ProductNumberLbl));
            Children.Add(Contract.Parameter('assetType', 'string', false, AssetTypeLbl));
            Children.Add(Contract.Parameter('unitOfMeasureCode', 'string', false, UnitLbl));
            Children.Add(Contract.Parameter('minimumQuantity', 'number', false, NonnegativeNumberLbl));
            Children.Add(Contract.Parameter('unitPrice', 'number', false, UnitPriceLbl));
            Children.Add(Contract.Parameter('lineDiscountPercent', 'number', false, DiscountLbl));
            Children.Add(Contract.Parameter('startingDate', 'string', false, DateParameterLbl));
            Children.Add(Contract.Parameter('endingDate', 'string', false, DateParameterLbl));
            LineParameter := Contract.Parameter('lines', 'array', false, LinesParameterLbl);
            LineParameter.Add('children', Children);
            Parameters.Add(LineParameter);
            AddStagedParameters(Parameters);
        end;
        exit(true);
    end;

    /// <summary>Declares the stored native result.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Clear(Response);
        Fields.Add(Contract.ResponseField('status', 'string', 'Success'));
        Fields.Add(Contract.ResponseField('priceListCode', 'string', CodeParameterLbl));
        Fields.Add(Contract.ResponseField('priceListStatus', 'string', 'Draft / Active'));
        if Activating then
            Fields.Add(Contract.ResponseField('linesActivated', 'integer', LineCountLbl))
        else begin
            Fields.Add(Contract.ResponseField('created', 'boolean', SetDescriptionLbl));
            Fields.Add(Contract.ResponseField('priceType', 'string', PriceTypeParameterLbl));
            Fields.Add(Contract.ResponseField('linesWritten', 'integer', LineCountLbl));
            Fields.Add(Contract.ResponseField('staged', 'boolean', StagedResponseLbl));
            Fields.Add(Contract.ResponseField('stagingId', 'string', StagingIdResponseLbl));
        end;
        Response.Add('contentType', 'text/json');
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Declares coded refusals and recovery guidance.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        StagedLines: Codeunit "Staged Lines ori";
    begin
        Clear(Errors);
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, ErrorWhenLbl, ErrorFixLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, ErrorWhenLbl, ErrorFixLbl));
        if Activating then
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ErrorWhenLbl, MissingNextStep()))
        else begin
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, SourceWhenLbl, SourceFixLbl));
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ProductWhenLbl, ProductFixLbl));
        end;
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ErrorWhenLbl, ErrorFixLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, FeaturePreconditionLbl, FeatureFixLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, PermissionErrLbl, PermissionNextLbl));
        Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ErrorWhenLbl, NativeNextLbl));
        if not Activating then begin
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, NoLinesWhenLbl, NoLinesFixLbl));
            Errors.Add(Contract.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, RecordWhenLbl, RecordFixLbl));
            StagedLines.AddErrors(Errors);
        end;
        exit(true);
    end;

    /// <summary>Declares a reversible native price maintenance write.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Preconditions: JsonArray;
    begin
        Clear(Effect);
        Effect.Add('effect', 'write');
        Effect.Add('writes', true);
        Effect.Add('posts', false);
        if Activating then
            Effect.Add('changes', ActivateChangesLbl)
        else
            Effect.Add('changes', SetChangesLbl);
        Effect.Add('idempotent', not Activating);
        Effect.Add('permissionSet', 'BIFROST Full ori');
        Preconditions.Add(PreconditionsLbl);
        Preconditions.Add(FeaturePreconditionLbl);
        Effect.Add('preconditions', Preconditions);
        exit(true);
    end;

    /// <summary>Links the two maintenance steps.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Related);
        Related.Add(Contract.RelatedEntry('Price.List.Set', SetDescriptionLbl));
        Related.Add(Contract.RelatedEntry('Price.List.Activate', ActivateDescriptionLbl));
        if not Activating then
            Related.Add(Contract.RelatedEntry('Data.Content.Convert', StageRelatedLbl));
        exit(true);
    end;

    /// <summary>Declares draft maintenance followed by verification and activation.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Clear(Workflow);
        Steps.Add(Contract.WorkflowStep('Price.List.Set', SetDescriptionLbl));
        Steps.Add(Contract.WorkflowStep('Price.List.Activate', ActivateDescriptionLbl));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Provides executable request examples.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        Contract: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Examples);
        if Activating then
            Examples.Add(Contract.Example(ActivateDescriptionLbl, '{"type":"Price.List.Activate","data":{"code":"BIFROST-PRICE"}}', '{"status":"Success","priceListCode":"BIFROST-PRICE","priceListStatus":"Active","linesActivated":1}'))
        else begin
            Examples.Add(Contract.Example(SetDescriptionLbl, '{"type":"Price.List.Set","data":{"code":"BIFROST-PRICE","priceType":"Sales","lines":[{"lineNo":10000,"assetType":"Item","productNo":"1000","unitPrice":25}]}}', '{"status":"Success","priceListCode":"BIFROST-PRICE","created":true,"priceType":"Sales","priceListStatus":"Draft","linesWritten":1}'));
            Examples.Add(Contract.Example(StagedExampleLbl, '{"type":"Price.List.Set","data":{"code":"BIFROST-PRICE","priceType":"Sales","stagingId":"6f1c2b0e-3a5d-4c1e-9b7a-2d4e6f8a0b1c","output":"staged"}}', '{"status":"Success","priceListCode":"BIFROST-PRICE","created":false,"priceType":"Sales","priceListStatus":"Draft","linesWritten":1,"staged":true,"stagingId":"a1b2c3d4-0e5f-4a6b-8c7d-9e0f1a2b3c4d"}'));
        end;
        exit(true);
    end;

    /// <summary>Returns the localized operation overview.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := GetDescription();
        exit(true);
    end;

    /// <summary>Returns complete localized field mapping and transaction guidance.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        StagedLines: Codeunit "Staged Lines ori";
    begin
        if Activating then
            Notes := ActivateNotesLbl
        else
            Notes := SetNotesLbl + StagedNotesLbl + ' ' + StagedLines.GetNotes();
        exit(true);
    end;

    /// <summary>Checks permissions and licensing, validates inputs, then isolates native writes.</summary>
    procedure Execute(var Argument: Record "Message Argument ori")
    var
        Process: Codeunit "Price List Process ori";
    begin
        if not HasNativePermission() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, PermissionErrLbl, '', '', '', PermissionNextLbl);
            exit;
        end;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if Argument.Subject <> '' then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, SubjectErrLbl, 'subject', '', '', SubjectNextLbl);
            exit;
        end;
        if not Process.ValidateRequest(Argument, Activating) then
            exit;
        // An error on a staged record is not caught: Foundation rolls the call back and names the record and the field in the
        // answer. Only Foundation knows the field, because the error text of Business Central does not name it.
        if Argument."Omit Commit" or Process.HasStagedInput() then
            Process.Run(Argument)
        else
            if not Process.Run(Argument) then
                Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, GetLastErrorText(), '', '', '', NativeNextLbl);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    local procedure AddStagedParameters(var Parameters: JsonArray)
    var
        StagedLines: Codeunit "Staged Lines ori";
        SharedParameters: JsonArray;
        Parameter: JsonObject;
        Token: JsonToken;
        NameToken: JsonToken;
        DescriptionToken: JsonToken;
    begin
        StagedLines.AddParameters(SharedParameters, 'AssetType, ProductNo_, VariantCode, WorkTypeCode, UnitofMeasureCode, AmountType, MinimumQuantity, StartingDate, EndingDate, UnitPrice (Sales) or DirectUnitCost (Purchase), LineDiscount_', 'LineNo_');
        foreach Token in SharedParameters do begin
            Parameter := Token.AsObject();
            Parameter.Get('name', NameToken);
            Parameter.Get('description', DescriptionToken);
            // The shared text on output says that the lines are in the answer. This type has never returned them.
            if NameToken.AsValue().AsText() = 'output' then
                Parameter.Replace('description', OutputParameterLbl)
            else
                Parameter.Replace('description', DescriptionToken.AsValue().AsText() + StagedParameterText());
            Parameters.Add(Parameter);
        end;
    end;

    local procedure StagedParameterText(): Text
    var
        Staged: Codeunit "Price List Staged ori";
    begin
        exit(StrSubstNo(StagedParameterLbl, JoinNames(Staged.GetHeaderFieldNames()), JoinNames(Staged.GetSecondNames().Keys())));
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

    local procedure MissingNextStep(): Text
    var
        NextLbl: Label 'Create the list with Price.List.Set first.', Comment = 'is-IS=Stofnaðu listann fyrst með Price.List.Set.';
    begin
        exit(NextLbl);
    end;
}
