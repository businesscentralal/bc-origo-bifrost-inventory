namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Origo.Bifrost;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Inventory.AssemblyOrder.Create message type.
/// </summary>
codeunit 96908 "Assembly Order Create Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";
        MessageCount: Integer;

    [Test]
    procedure Create_AllRequiredFields_ReturnsSuccess()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
        DocumentNoToken, StatusToken : JsonToken;
    begin
        // [SCENARIO] Create assembly order with item, quantity and due date
        // [GIVEN] An assembly item with BOM
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);

        // [GIVEN] Create request
        RequestJson.Add('itemNo', ParentItem."No.");
        RequestJson.Add('quantity', 5);
        RequestJson.Add('dueDate', Format(WorkDate(), 0, 9));

        // [WHEN] Task runs
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", RequestJson, ResponseJson);

        // [THEN] Success response with documentNo, and header exists
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status should be Success');
        Assert.IsTrue(ResponseJson.Get('documentNo', DocumentNoToken), 'documentNo missing');
        Assert.IsTrue(
            AssemblyHeader.Get(AssemblyHeader."Document Type"::Order, DocumentNoToken.AsValue().AsCode()),
            'Assembly header should exist');
        Assert.AreEqual(ParentItem."No.", AssemblyHeader."Item No.", 'Item No. mismatch');
    end;

    /// <summary>A subject is still ignored, also when it is the number of an existing order (#336).</summary>
    [Test]
    procedure Issue336_SubjectIsIgnored()
    var
        ParentItem, ComponentItem : Record Item;
        ExistingHeader, NewHeader : Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        CreateExistingOrder(ExistingHeader, ParentItem."No.");
        RequestJson.Add('itemNo', ParentItem."No.");
        RequestJson.Add('quantity', 5);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", ExistingHeader."No.", RequestJson, ResponseJson);
        AssertSuccess(ResponseJson);
        Assert.AreNotEqual(ExistingHeader."No.", GetResponseText(ResponseJson, 'documentNo'), 'A new order is created.');
        NewHeader.Get(NewHeader."Document Type"::Order, GetResponseText(ResponseJson, 'documentNo'));
        Assert.AreEqual(5, NewHeader.Quantity, 'Quantity of the new order.');
        ExistingHeader.Get(ExistingHeader."Document Type", ExistingHeader."No.");
        Assert.AreEqual(2, ExistingHeader.Quantity, 'The order in subject is unchanged.');
    end;

    /// <summary>Every formerly accepted order key stays ignored without a target chapter (#336 AC4).</summary>
    [Test]
    procedure Issue336_ExistingOrderKeys_StayAccepted()
    var
        KeyName: Text;
    begin
        foreach KeyName in 'documentNo,assemblyOrderNo,no,systemId,recordSystemId,id'.Split(',') do
            VerifyIgnoredOrderKeys(KeyName);
    end;

    /// <summary>Combined identifiers and a subject do not select or change an existing order (#336 AC4).</summary>
    [Test]
    procedure Issue336_CombinedOrderKeys_StayAccepted()
    begin
        VerifyIgnoredOrderKeys('documentNo,assemblyOrderNo,no,systemId,recordSystemId,id');
    end;

    /// <summary>Compatibility declarations do not accept unrelated unknown keys (#336 AC4).</summary>
    [Test]
    procedure Issue336_UnknownKey_IsStillRefused()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        RequestJson.Add('itemNo', ParentItem."No.");
        RequestJson.Add('quantity', 5);
        RequestJson.Add('documentNo', 'ORDER-336');
        RequestJson.Add('unknownOrderKey336', 'UNKNOWN');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", RequestJson, ResponseJson);
        Assert.AreEqual('UnknownParameter', GetResponseText(ResponseJson, 'code'), 'Unrelated keys stay refused.');
        AssemblyHeader.SetRange("Item No.", ParentItem."No.");
        Assert.RecordIsEmpty(AssemblyHeader);
    end;

    local procedure CreateExistingOrder(var AssemblyHeader: Record "Assembly Header"; ItemNo: Code[20])
    var
        LibraryAssembly: Codeunit "Library - Assembly";
    begin
        // A later due date keeps the component lines off the past, so creating the fixture opens no message box.
        LibraryAssembly.CreateAssemblyHeader(AssemblyHeader, WorkDate() + 30, ItemNo, '', 2, '');
    end;

    local procedure VerifyIgnoredOrderKeys(KeyNames: Text)
    var
        ParentItem, ComponentItem : Record Item;
        ExistingHeader, NewHeader : Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
        KeyName: Text;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        CreateExistingOrder(ExistingHeader, ParentItem."No.");
        RequestJson.Add('itemNo', ParentItem."No.");
        RequestJson.Add('quantity', 5);
        foreach KeyName in KeyNames.Split(',') do
            if KeyName in ['systemId', 'recordSystemId', 'id'] then
                RequestJson.Add(KeyName, Format(ExistingHeader.SystemId, 0, 4))
            else
                RequestJson.Add(KeyName, ExistingHeader."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", ExistingHeader."No.", RequestJson, ResponseJson);
        AssertSuccess(ResponseJson);
        Assert.AreNotEqual(ExistingHeader."No.", GetResponseText(ResponseJson, 'documentNo'), KeyNames + ': creates a new order.');
        NewHeader.Get(NewHeader."Document Type"::Order, GetResponseText(ResponseJson, 'documentNo'));
        Assert.AreEqual(5, NewHeader.Quantity, KeyNames + ': new order quantity.');
        ExistingHeader.Get(ExistingHeader."Document Type", ExistingHeader."No.");
        Assert.AreEqual(2, ExistingHeader.Quantity, KeyNames + ': existing order is unchanged.');
    end;

    [Test]
    procedure Create_MissingItemNo_ReturnsError()
    var
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        // [SCENARIO] Missing itemNo produces Error response
        // [GIVEN] Request with no itemNo
        RequestJson.Add('quantity', 1);

        // [WHEN] Task runs
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", RequestJson, ResponseJson);

        // [THEN] Error response
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'Status should be Error');
    end;

    [Test]
    procedure AssemblyCreate_BadPostingDate_IsAnError()
    var
        RequestJson, ResponseJson : JsonObject;
        ResponseText: Text;
    begin
        GlobalLanguage(1033);
        // [SCENARIO] Inventory.AssemblyOrder.Create rejects a bad postingDate instead of ignoring it.
        RequestJson.Add('itemNo', 'ITEM-DATE');
        RequestJson.Add('quantity', 1);
        RequestJson.Add('postingDate', '26.09.2026');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", RequestJson, ResponseJson);

        ResponseJson.WriteTo(ResponseText);
        Assert.IsTrue(StrPos(ResponseText, 'postingDate') > 0, ResponseText);
        Assert.IsTrue(StrPos(ResponseText, '2026-09-26') > 0, ResponseText);
    end;


    /// <summary>Issue 300 AC07: English contract help documents the description limit and defaults.</summary>
    [Test]
    procedure Scenario_AC07_DescriptionHelp1033()
    begin
        // Story #300 AC07 | Time: None | Risk: Help contract regression.
        AssertDescriptionHelp(1033);
    end;

    /// <summary>Issue 300 AC07: Icelandic requests retain the canonical description parameter help.</summary>
    [Test]
    procedure Scenario_AC07_DescriptionHelp1039()
    begin
        // Story #300 AC07 | Time: None | Risk: Help contract regression.
        AssertDescriptionHelp(1039);
    end;

    local procedure AssertDescriptionHelp(LanguageId: Integer)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Parameters: JsonArray;
        Parameter: JsonToken;
        Token: JsonToken;
        Description: Text;
        PreviousLanguage: Integer;
        ContractFound: Boolean;
        DescriptionFound: Boolean;
    begin
        // Pure help contract: exercise the same registered reader used by MCP, without creating records.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ContractFound := ContractMgt.GetContract("Message Type ori"::"Inventory.AssemblyOrder.Create", Contract);
        GlobalLanguage(PreviousLanguage);

        Assert.IsTrue(ContractFound, 'Assembly Order Create must publish a help contract.');
        Assert.IsTrue(Contract.Get('parameters', Token), 'The parameters chapter must exist.');
        Parameters := Token.AsArray();
        foreach Parameter in Parameters do begin
            Assert.IsTrue(Parameter.AsObject().Get('name', Token), 'Every parameter must have a name.');
            if Token.AsValue().AsText() = 'description' then begin
                DescriptionFound := true;
                Assert.IsTrue(Parameter.AsObject().Get('description', Token), 'The description parameter must have help.');
                Description := Token.AsValue().AsText();
                // Structured chapters are canonical English for both LCIDs (Foundation #777/#1239).
                Assert.IsTrue(Description.Contains('at most 100 characters'), 'Description help must state the 100-character limit.');
                Assert.IsTrue(Description.Contains('When omitted or empty'), 'Description help must cover both omission and empty input.');
                Assert.IsTrue(Description.Contains('defaults to the item description'), 'Description help must state the item-description default.');
            end;
        end;
        Assert.IsTrue(DescriptionFound, 'Assembly Order Create must declare the description parameter.');
    end;

    /// <summary>Issue 300 AC01/02: custom text survives every refresh mode in the response and stored header.</summary>
    [Test]
    procedure Scenario_AC01_AC02_CustomDescription()
    var
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 2 do begin
            VerifyDescription('X custom assembly description', true, RefreshMode);
            VerifyDescription('X', true, RefreshMode);
            VerifyDescription(PadStr('X', 100, 'a'), true, RefreshMode);
        end;
    end;

    /// <summary>Issue 300 AC03: retaining the description does not change the refreshed BOM.</summary>
    [Test]
    procedure Scenario_AC03_ExactBOM()
    var
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 1 do
            VerifyExactBOM(RefreshMode);
    end;

    /// <summary>Issue 300 AC04/05: omitted and empty descriptions retain the item default.</summary>
    [Test]
    procedure Scenario_AC04_AC05_DefaultDescription()
    var
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 2 do begin
            VerifyDescription('', false, RefreshMode);
            VerifyDescription('', true, RefreshMode);
        end;
    end;

    /// <summary>Issue 300 AC06: the created custom description is transferred by native posting.</summary>
    [Test]
    procedure Scenario_AC06_PostedDescription()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        PostedHeader: Record "Posted Assembly Header";
        Request: JsonObject;
        Response: JsonObject;
        OrderNo: Code[20];
    begin
        // Issue 300 AC06 | Time: WorkDate for native posting | Risk: None.
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Helper.CreatePositiveAdjustment(ComponentItem."No.", 100);
        Request.Add('description', 'X posted assembly description');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        Assert.AreEqual('Success', GetResponseText(Response, 'status'), 'Create succeeds before posting.');
        OrderNo := CopyStr(GetResponseText(Response, 'documentNo'), 1, MaxStrLen(OrderNo));
        Clear(Request);
        Clear(Response);
        Request.Add('documentNo', OrderNo);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Post", Request, Response);
        Assert.AreEqual('Success', GetResponseText(Response, 'status'), 'Posting succeeds.');
        PostedHeader.SetRange("Order No.", OrderNo);
        Assert.AreEqual(1, PostedHeader.Count(), 'Exactly one posted assembly header.');
        PostedHeader.FindFirst();
        Assert.AreEqual('X posted assembly description', PostedHeader.Description, 'Posted description is preserved.');
    end;

    /// <summary>Issue 300 AC08/11: a numeric description is refused before creating a header.</summary>
    [Test]
    procedure Scenario_AC08_AC11_NumericDescription()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('description', 123);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertRefusal(Response, 'InvalidParameterFormat', 'description', ParentItem."No.");
    end;

    /// <summary>Issue 300 AC09/11: overlength text is refused without truncation or a new header.</summary>
    [Test]
    procedure Scenario_AC09_AC11_TooLongDescription()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('description', PadStr('X', 101, 'a'));
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertRefusal(Response, 'InvalidParameter', 'description', ParentItem."No.");
    end;

    /// <summary>Issue 300 AC10/11: the existing item field restriction still prevents header creation.</summary>
    [Test]
    procedure Scenario_AC10_AC11_RestrictedItemNo()
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        User: Record User;
        FieldAccess: TestPage "Field Accesses ori";
        Request: JsonObject;
        Response: JsonObject;
        PreviousRestriction: Text;
        UserName: Text;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        User.Get(UserSecurityId());
        UserName := User."Full Name";
        if UserName = '' then
            UserName := User."User Name";
        FieldAccess.OpenEdit();
        FieldAccess.CurrentUserName.SetValue(UserName);
        FieldAccess.Filter.SetFilter("Table No.", Format(Database::"Assembly Header"));
        FieldAccess.Filter.SetFilter("Field No.", Format(Header.FieldNo("Item No.")));
        if not FieldAccess.First() then begin
            FieldAccess.New();
            FieldAccess."Table No.".SetValue(Database::"Assembly Header");
            FieldAccess."Field No.".SetValue(Header.FieldNo("Item No."));
            // A new row starts as Both. Restore it to None, so the next tests can write the field.
            PreviousRestriction := 'None';
        end else
            PreviousRestriction := FieldAccess."Restriction Type".Value();
        FieldAccess."Restriction Type".SetValue('Write');
        FieldAccess.Close();
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        FieldAccess.OpenEdit();
        FieldAccess.CurrentUserName.SetValue(UserName);
        FieldAccess.Filter.SetFilter("Table No.", Format(Database::"Assembly Header"));
        FieldAccess.Filter.SetFilter("Field No.", Format(Header.FieldNo("Item No.")));
        Assert.IsTrue(FieldAccess.First(), 'Restore the owned restriction.');
        FieldAccess."Restriction Type".SetValue(PreviousRestriction);
        FieldAccess.Close();
        AssertRefusal(Response, 'PermissionDenied', 'itemNo', ParentItem."No.");
    end;

    /// <summary>Issue 333: the sent part quantity and starting date survive every refresh mode, and the BOM lines are rebuilt.</summary>
    [Test]
    [HandlerFunctions('KeepOtherDatesHandler')]
    procedure Issue333_SentValues_SurviveEveryRefreshMode()
    var
        Header: Record "Assembly Header";
        RefreshMode: Integer;
    begin
        // [SCENARIO] quantityToAssemble 2.5 and startingDate are stored and answered as sent, for omitted, true and false refreshLines.
        for RefreshMode := 0 to 2 do begin
            CreateIssue333Order(RefreshMode, true, true, Header);
            Assert.AreEqual(2.5, Header."Quantity to Assemble", 'Sent quantity to assemble.');
            Assert.AreEqual(DMY2Date(21, 10, 2026), Header."Starting Date", 'Sent starting date.');
            Assert.AreEqual(DMY2Date(24, 10, 2026), Header."Ending Date", 'Sent ending date.');
            Assert.AreEqual(DMY2Date(25, 10, 2026), Header."Due Date", 'Sent due date.');
        end;
    end;

    /// <summary>Issue 333: a field that is left out keeps the Business Central default while the other sent field is kept.</summary>
    [Test]
    [HandlerFunctions('KeepOtherDatesHandler')]
    procedure Issue333_OmittedQuantityToAssemble_IsFullQuantity()
    var
        Header: Record "Assembly Header";
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 2 do begin
            CreateIssue333Order(RefreshMode, false, true, Header);
            Assert.AreEqual(4, Header."Quantity to Assemble", 'Default quantity to assemble is the order quantity.');
            Assert.AreEqual(DMY2Date(21, 10, 2026), Header."Starting Date", 'Sent starting date.');
        end;
    end;

    /// <summary>Issue 333: without a starting date Business Central calculates it from the ending date.</summary>
    [Test]
    procedure Issue333_OmittedStartingDate_IsCalculated()
    var
        Header: Record "Assembly Header";
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 2 do begin
            CreateIssue333Order(RefreshMode, true, false, Header);
            Assert.AreEqual(2.5, Header."Quantity to Assemble", 'Sent quantity to assemble.');
            Assert.AreEqual(Header.CalcStartDateFromEndDate(Header."Ending Date"), Header."Starting Date", 'Default starting date.');

            CreateIssue333Order(RefreshMode, false, false, Header);
            Assert.AreEqual(4, Header."Quantity to Assemble", 'Default quantity to assemble is the order quantity.');
            Assert.AreEqual(Header.CalcStartDateFromEndDate(Header."Ending Date"), Header."Starting Date", 'Default starting date.');
        end;
    end;

    /// <summary>Issue 333: zero is not applied, as documented (used only when greater than zero).</summary>
    [Test]
    procedure Issue333_ZeroQuantityToAssemble_IsNotApplied()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        Request, Response : JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('quantityToAssemble', 0);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertSuccess(Response);
        Header.Get(Header."Document Type"::Order, GetResponseText(Response, 'documentNo'));
        Assert.AreEqual(4, Header."Quantity to Assemble", 'Zero keeps the default.');
    end;

    /// <summary>Issue 333: the refresh keeps the sent unit of measure and builds the lines for that unit.</summary>
    [Test]
    procedure Issue333_SentUnitOfMeasure_SurvivesRefresh()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        Line: Record "Assembly Line";
        LibraryInventory: Codeunit "Library - Inventory";
        Request, Response : JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnitOfMeasure, ParentItem."No.", 2);
        Request.Add('unitOfMeasureCode', ItemUnitOfMeasure.Code);
        Request.Add('quantityToAssemble', 2.5);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertSuccess(Response);
        Assert.AreEqual(ItemUnitOfMeasure.Code, GetResponseText(Response, 'unitOfMeasureCode'), 'Answered unit.');
        Header.Get(Header."Document Type"::Order, GetResponseText(Response, 'documentNo'));
        Assert.AreEqual(ItemUnitOfMeasure.Code, Header."Unit of Measure Code", 'Stored unit.');
        Assert.AreEqual(2.5, Header."Quantity to Assemble", 'Sent quantity to assemble.');
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Assert.AreEqual(1, Line.Count(), 'One component line.');
        Line.FindFirst();
        Assert.AreEqual(8, Line.Quantity, 'Four units of two base units each.');
    end;

    /// <summary>Issue 333: values in the wrong format are refused and no order is created.</summary>
    [Test]
    procedure Issue333_InvalidValues_AreRefused()
    var
        ParentItem, ComponentItem : Record Item;
        Request, Response : JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('quantityToAssemble', 'two');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertRefusal(Response, 'InvalidParameterFormat', 'quantityToAssemble', ParentItem."No.");

        Clear(Response);
        Request.Replace('quantityToAssemble', 2.5);
        Request.Add('startingDate', '21.10.2026');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertRefusal(Response, 'InvalidParameterFormat', 'startingDate', ParentItem."No.");
    end;

    /// <summary>Issue 333: a caller with Bifrost Full Access and the native business user permissions, not SUPER, gets the sent values.</summary>
    [Test]
    procedure Issue333_RestrictedCaller_KeepsSentQuantity()
    var
        ParentItem, ComponentItem : Record Item;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request, Response : JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('quantityToAssemble', 2.5);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        LowerPermissions.SetOutsideO365Scope();
        AssertSuccess(Response);
        Assert.AreEqual(2.5, GetResponseDecimal(Response, 'quantityToAssemble'), 'Sent quantity to assemble.');
        Assert.AreEqual(1, GetResponseDecimal(Response, 'lineCount'), 'The BOM line is created.');
        Assert.AreEqual(1, GetWarnings(Response).Count(), 'The default starting date is before the work date.');
    end;

    /// <summary>Issue 369: components due before the work date give one warning and no message box, in both languages and every refresh mode.</summary>
    [Test]
    procedure Issue369_EarlyDueDate_GivesOneWarning()
    var
        Response: JsonObject;
        Language, RefreshMode : Integer;
    begin
        // Without a message handler the test fails when Business Central opens the message box.
        foreach Language in LanguageList() do
            for RefreshMode := 0 to 2 do begin
                Response := CreateIssue369Order(WorkDate() - 1, RefreshMode, Language);
                AssertOneWarning(Response, WorkDate() - 1, Language);
            end;
    end;

    /// <summary>Issue 369: components due on or after the work date give an empty warnings field.</summary>
    [Test]
    procedure Issue369_LaterDueDate_GivesNoWarning()
    var
        Language, RefreshMode : Integer;
    begin
        foreach Language in LanguageList() do
            for RefreshMode := 0 to 2 do begin
                AssertNoWarnings(CreateIssue369Order(WorkDate(), RefreshMode, Language));
                AssertNoWarnings(CreateIssue369Order(WorkDate() + 20, RefreshMode, Language));
            end;
    end;

    /// <summary>Issue 369: a refused request answers with the error only and creates no order.</summary>
    [Test]
    procedure Issue369_RefusedRequest_HasNoWarnings()
    var
        ParentItem, ComponentItem : Record Item;
        Request, Response : JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('dueDate', '01.01.2020');
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        AssertRefusal(Response, 'InvalidParameterFormat', 'dueDate', ParentItem."No.");
        Assert.IsFalse(Response.Contains('warnings'), 'An error answer has no warnings field.');
    end;

    /// <summary>Issue 369: a blocked parent item fails while the header is validated. The message box is not left switched off for later work in the session.</summary>
    [Test]
    [HandlerFunctions('CountMessageHandler')]
    procedure Issue369_MessageBoxIsBackAfterAnError()
    var
        ParentItem, ComponentItem : Record Item;
        Header: Record "Assembly Header";
        AssemblyLineManagement: Codeunit "Assembly Line Management";
        Request, Response : JsonObject;
    begin
        Response := CreateIssue369Order(WorkDate() - 1, 0, 1033);
        Header.Get(Header."Document Type"::Order, GetResponseText(Response, 'documentNo'));
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        ParentItem.Validate(Blocked, true);
        ParentItem.Modify(true);
        Commit(); // Keep the fixture across the rollback of the refused call.
        MessageCount := 0;

        asserterror Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        Assert.IsTrue(GetLastErrorText().Contains(ParentItem."No."), GetLastErrorText());
        Assert.AreEqual(0, MessageCount, 'No message box during the call.');

        AssemblyLineManagement.UpdateAssemblyLines(Header, Header, Header.FieldNo("Item No."), true, 0, Header.FieldNo("Item No."));

        Assert.AreEqual(1, MessageCount, 'The native message box is back after the error.');
    end;

    /// <summary>Issue 369: the help lists the field warnings, in English for both languages.</summary>
    [Test]
    procedure Issue369_Help_ListsWarnings()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        FieldToken, Token : JsonToken;
        Language, PreviousLanguage, Found : Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        foreach Language in LanguageList() do begin
            Clear(Contract);
            GlobalLanguage(Language);
            Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Inventory.AssemblyOrder.Create", Contract), 'The type has a help contract.');
            GlobalLanguage(PreviousLanguage);
            Found := 0;
            Contract.SelectToken('response.fields', Token);
            foreach FieldToken in Token.AsArray() do begin
                FieldToken.AsObject().Get('name', Token);
                if Token.AsValue().AsText() = 'warnings' then begin
                    Found += 1;
                    FieldToken.AsObject().Get('type', Token);
                    Assert.AreEqual('array', Token.AsValue().AsText(), 'Type of warnings.');
                    FieldToken.AsObject().Get('description', Token);
                    Assert.IsTrue(Token.AsValue().AsText().Contains('due before the work date'), Token.AsValue().AsText());
                end;
            end;
            Assert.AreEqual(1, Found, 'The help lists warnings once.');
        end;
    end;

    local procedure CreateIssue369Order(EndingDate: Date; RefreshMode: Integer; Language: Integer) Response: JsonObject
    var
        ParentItem, ComponentItem, SecondComponentItem : Record Item;
        BOMComponent: Record "BOM Component";
        Line: Record "Assembly Line";
        LibraryAssembly: Codeunit "Library - Assembly";
        LibraryInventory: Codeunit "Library - Inventory";
        Request: JsonObject;
        PreviousLanguage: Integer;
    begin
        // Two components, so a warning per line would be seen. Without a lead time the components are due on the ending date.
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        LibraryInventory.CreateItem(SecondComponentItem);
        LibraryAssembly.CreateAssemblyListComponent(
            BOMComponent.Type::Item, SecondComponentItem."No.", ParentItem."No.", '', BOMComponent."Resource Usage Type", 1, true);
        Request.Add('dueDate', Format(EndingDate + 1, 0, 9));
        Request.Add('endingDate', Format(EndingDate, 0, 9));
        AddRefreshMode(Request, RefreshMode);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(Language);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        GlobalLanguage(PreviousLanguage);
        AssertSuccess(Response);
        Line.SetRange("Document Type", Line."Document Type"::Order);
        Line.SetRange("Document No.", GetResponseText(Response, 'documentNo'));
        Line.SetRange("Due Date", EndingDate);
        Assert.AreEqual(2, Line.Count(), 'Both components are stored and due on the ending date.');
    end;

    local procedure AssertNoWarnings(Response: JsonObject)
    begin
        Assert.AreEqual(0, GetWarnings(Response).Count(), 'warnings must be empty.');
    end;

    local procedure AssertOneWarning(Response: JsonObject; DueDate: Date; Language: Integer)
    var
        Token: JsonToken;
        Expected: Text;
        EnglishTok: Label 'The due date %1 is before the work date %2 on one or more component lines.', Locked = true;
        IcelandicTok: Label 'Eindaginn %1 er á undan vinnudagsetningunni %2 í einni eða fleiri íhlutalínum.', Locked = true;
    begin
        Assert.AreEqual(1, GetWarnings(Response).Count(), 'Exactly one warning.');
        GetWarnings(Response).Get(0, Token);
        if Language = 1039 then
            Expected := StrSubstNo(IcelandicTok, Format(DueDate, 0, 9), Format(WorkDate(), 0, 9))
        else
            Expected := StrSubstNo(EnglishTok, Format(DueDate, 0, 9), Format(WorkDate(), 0, 9));
        Assert.AreEqual(Expected, Token.AsValue().AsText(), 'Warning text.');
    end;

    local procedure GetWarnings(Response: JsonObject): JsonArray
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get('warnings', Token), ResponseText);
        exit(Token.AsArray());
    end;

    local procedure LanguageList() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure CreateIssue333Order(RefreshMode: Integer; SendQuantityToAssemble: Boolean; SendStartingDate: Boolean; var Header: Record "Assembly Header")
    var
        ParentItem, ComponentItem : Record Item;
        Line: Record "Assembly Line";
        Request, Response : JsonObject;
        PreviousWorkDate: Date;
    begin
        // Time: the work date is the posting date of the reproduction, so no component is due before the work date.
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('postingDate', '2026-10-20');
        Request.Add('endingDate', '2026-10-24');
        Request.Add('dueDate', '2026-10-25');
        if SendStartingDate then
            Request.Add('startingDate', '2026-10-21');
        if SendQuantityToAssemble then
            Request.Add('quantityToAssemble', 2.5);
        AddRefreshMode(Request, RefreshMode);
        PreviousWorkDate := WorkDate();
        WorkDate(DMY2Date(20, 10, 2026));
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        WorkDate(PreviousWorkDate);

        AssertSuccess(Response);
        Header.Get(Header."Document Type"::Order, GetResponseText(Response, 'documentNo'));
        Assert.AreEqual(Header."Quantity to Assemble", GetResponseDecimal(Response, 'quantityToAssemble'), 'Answered and stored quantity to assemble.');
        Assert.AreEqual(Format(Header."Starting Date", 0, 9), GetResponseText(Response, 'startingDate'), 'Answered and stored starting date.');
        Assert.AreEqual(4, Header.Quantity, 'Order quantity.');
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Assert.AreEqual(1, Line.Count(), 'One component line.');
        Line.FindFirst();
        Assert.AreEqual(ComponentItem."No.", Line."No.", 'Component of the BOM.');
        Assert.AreEqual(4, Line.Quantity, 'Component quantity for the whole order.');
        Assert.AreEqual(1, Line."Quantity per", 'Quantity per of the BOM.');
        Assert.AreEqual(ComponentItem."Base Unit of Measure", Line."Unit of Measure Code", 'Component base unit.');
        Assert.AreEqual(Header."Quantity to Assemble", Line."Quantity to Consume", 'The component is consumed for the quantity to assemble.');
        Assert.AreEqual(Header."Starting Date", Line."Due Date", 'The component is due on the starting date.');
    end;

    local procedure GetResponseDecimal(Response: JsonObject; PropertyName: Text): Decimal
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(PropertyName, Token), 'Response property missing: ' + PropertyName);
        exit(Token.AsValue().AsDecimal());
    end;

    local procedure AssertSuccess(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', GetResponseText(Response, 'status'), ResponseText);
    end;

    local procedure VerifyDescription(Description: Text; IncludeDescription: Boolean; RefreshMode: Integer)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Header: Record "Assembly Header";
        Request: JsonObject;
        Response: JsonObject;
        ExpectedDescription: Text;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        ExpectedDescription := ParentItem.Description;
        if IncludeDescription then
            Request.Add('description', Description);
        if Description <> '' then
            ExpectedDescription := Description;
        AddRefreshMode(Request, RefreshMode);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        Assert.AreEqual('Success', GetResponseText(Response, 'status'), 'Create succeeds.');
        Assert.AreEqual(ExpectedDescription, GetResponseText(Response, 'description'), 'Response description is exact.');
        Header.Get(Header."Document Type"::Order, GetResponseText(Response, 'documentNo'));
        Assert.AreEqual(ExpectedDescription, Header.Description, 'Stored description is exact.');
    end;

    local procedure VerifyExactBOM(RefreshMode: Integer)
    var
        ParentItem: Record Item;
        ComponentItem: Record Item;
        Line: Record "Assembly Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        CreateDescriptionFixture(ParentItem, ComponentItem, Request);
        Request.Add('description', 'X exact BOM description');
        AddRefreshMode(Request, RefreshMode);
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.Create", Request, Response);
        Assert.AreEqual('Success', GetResponseText(Response, 'status'), 'Create succeeds.');
        Line.SetRange("Document Type", Line."Document Type"::Order);
        Line.SetRange("Document No.", GetResponseText(Response, 'documentNo'));
        Assert.AreEqual(1, Line.Count(), 'No missing or extra component lines.');
        Line.FindFirst();
        Assert.AreEqual(Line.Type::Item, Line.Type, 'Component is an item.');
        Assert.AreEqual(ComponentItem."No.", Line."No.", 'Component matches the seeded BOM.');
        Assert.AreEqual(4, Line.Quantity, 'Order quantity times BOM quantity per.');
        Assert.AreEqual(1, Line."Quantity per", 'BOM quantity per is unchanged.');
        Assert.AreEqual(ComponentItem."Base Unit of Measure", Line."Unit of Measure Code", 'Component base unit.');
    end;

    local procedure CreateDescriptionFixture(var ParentItem: Record Item; var ComponentItem: Record Item; var Request: JsonObject)
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        ParentItem.Validate(Description, 'X default assembly description');
        ParentItem.Modify(true);
        Request.Add('itemNo', ParentItem."No.");
        Request.Add('quantity', 4);
    end;

    local procedure AddRefreshMode(var Request: JsonObject; RefreshMode: Integer)
    begin
        if RefreshMode > 0 then
            Request.Add('refreshLines', RefreshMode = 1);
    end;

    local procedure GetResponseText(Response: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(PropertyName, Token), 'Response property missing: ' + PropertyName);
        exit(Token.AsValue().AsText());
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; ParameterName: Text; ParentItemNo: Code[20])
    var
        Header: Record "Assembly Header";
    begin
        Assert.AreEqual('Error', GetResponseText(Response, 'status'), 'Invalid request is refused.');
        Assert.AreEqual(ExpectedCode, GetResponseText(Response, 'code'), 'Exact error code.');
        Assert.AreEqual(ParameterName, GetResponseText(Response, 'parameter'), 'Exact invalid parameter.');
        Header.SetRange("Item No.", ParentItemNo);
        Assert.IsTrue(Header.IsEmpty(), 'Refused input must not create any header for the uniquely seeded item.');
    end;

    [MessageHandler]
    procedure CountMessageHandler(Message: Text[1024])
    begin
        MessageCount += 1;
    end;

    [ConfirmHandler]
    procedure KeepOtherDatesHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        // The starting date asks to move the ending and due date. The service call keeps both.
        Reply := false;
    end;
}
