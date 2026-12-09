namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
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

    [Test]
    [HandlerFunctions('MessageHandler')]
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
    [HandlerFunctions('MessageHandler')]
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
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_AC03_ExactBOM()
    var
        RefreshMode: Integer;
    begin
        for RefreshMode := 0 to 1 do
            VerifyExactBOM(RefreshMode);
    end;

    /// <summary>Issue 300 AC04/05: omitted and empty descriptions retain the item default.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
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
    [HandlerFunctions('MessageHandler')]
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
        end;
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
    procedure MessageHandler(Message: Text[1024])
    begin
        // Swallow BC base-app informational messages (e.g. due-date warning on assembly lines).
    end;
}
