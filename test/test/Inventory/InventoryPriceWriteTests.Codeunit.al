namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Story #4 price acceptance: native writes, explicit selection, parameter/field refusals and rollback.</summary>
codeunit 96939 "Inventory Price Write Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        ContractLibrary: Codeunit "Inventory Test Library ori";
        LibraryInventory: Codeunit "Library - Inventory";
        Helper: Codeunit "Transfer Order Test Helper";
        PriceWrite: Codeunit "Inventory Card Write ori";
        SessionLanguageId: Integer;

    /// <summary>Actual native validation updates the selected item and returns stored before/after prices.</summary>
    [Test]
    procedure UpdatePrice_Subject_ValidatesAndReturnsStoredPrice()
    var
        Item: Record Item;
        OtherItem: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Observer: Codeunit "Inventory Price Write Observer";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        InitializeLanguage();
        // Story #4 price decision | Time: independent | Risk: caller scope and truthful response.
        CreateItem(Item);
        CreateItem(OtherItem);
        Request.Add('unitPrice', 25.5);
        Request.Add('itemNo', OtherItem."No.");
        InitArgument(TempArgument, Item."No.", Request);
        Observer.SetItem(Item."No.", false);
        BindSubscription(Observer);
        PriceWrite.UpdatePrice(TempArgument);
        UnbindSubscription(Observer);
        Assert.AreEqual(1, Observer.Validations(), 'Exactly one native Unit Price validation.');
        Item.Get(Item."No.");
        OtherItem.Get(OtherItem."No.");
        Assert.AreEqual(25.5, Item."Unit Price", 'Selected item stored price.');
        Assert.AreEqual(10, OtherItem."Unit Price", 'Foundation subject precedence preserves the other item.');
        Response := TempArgument.GetResponseJson();
        ContractLibrary.AssertResponseContract("Message Type ori"::"Inventory.Price.Update", Response);
        Response.Get('previousUnitPrice', Token);
        Assert.AreEqual(10, Token.AsValue().AsDecimal(), 'Actual previous price.');
        Response.Get('unitPrice', Token);
        Assert.AreEqual(Item."Unit Price", Token.AsValue().AsDecimal(), 'Actual resulting price.');
    end;

    /// <summary>SystemId resolves one item; explicit zero is a valid intended price.</summary>
    [Test]
    procedure UpdatePrice_SystemId_SupportsZeroPrice()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Request.Add('itemId', Format(Item.SystemId, 0, 4));
        Request.Add('unitPrice', 0);
        InitArgument(TempArgument, '', Request);
        PriceWrite.UpdatePrice(TempArgument);
        Item.Get(Item."No.");
        Assert.AreEqual(0, Item."Unit Price", 'Explicit numeric zero is not missing.');
    end;

    /// <summary>Native single-item views accept invariant decimal strings supported by Foundation.</summary>
    [Test]
    procedure UpdatePrice_TableView_ResolvesOneItem()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Item.SetRange("No.", Item."No.");
        Request.Add('tableView', EnglishView(Item));
        Request.Add('unitPrice', '12.75');
        InitArgument(TempArgument, '', Request);
        PriceWrite.UpdatePrice(TempArgument);
        Item.Get(Item."No.");
        Assert.AreEqual(12.75, Item."Unit Price", 'Invariant decimal parsed by Foundation.');
    end;

    /// <summary>Multi-item selection never silently writes the first match.</summary>
    [Test]
    procedure UpdatePrice_MultipleItems_RefusesWithoutWrites()
    var
        Item: Record Item;
        OtherItem: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        CreateItem(OtherItem);
        Item.SetFilter("No.", '%1|%2', Item."No.", OtherItem."No.");
        Request.Add('tableView', EnglishView(Item));
        Request.Add('unitPrice', 99);
        InitArgument(TempArgument, '', Request);
        Commit();
        VerifyRefused(TempArgument, 'AmbiguousRecord', 'itemNo', 'exactly one item');
        Item.Get(Item."No.");
        OtherItem.Get(OtherItem."No.");
        Assert.AreEqual(10, Item."Unit Price", 'First item unchanged.');
        Assert.AreEqual(10, OtherItem."Unit Price", 'Second item unchanged.');
    end;

    /// <summary>The shipping transaction rolls back real subscriber writes before a validation error.</summary>
    [Test]
    procedure UpdatePrice_NativeFailure_RollsBackSubscriberWrite()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Inventory Write Process ori";
        Observer: Codeunit "Inventory Price Write Observer";
        Request: JsonObject;
        PreviousDescription: Text;
    begin
        InitializeLanguage();
        CreateItem(Item);
        PreviousDescription := Item.Description;
        Request.Add('unitPrice', 99);
        InitArgument(TempArgument, Item."No.", Request);
        Observer.SetItem(Item."No.", true);
        BindSubscription(Observer);
        Commit();
        Process.SetOperation('PriceUpdate');
        Assert.IsFalse(Process.Run(TempArgument), 'Native validation fails the transaction.');
        Assert.ExpectedError('Owned native price validation failure');
        UnbindSubscription(Observer);
        Item.Get(Item."No.");
        Assert.AreEqual(PreviousDescription, Item.Description, 'Subscriber database write rolled back.');
        Assert.AreEqual(10, Item."Unit Price", 'Price rolled back.');
    end;

    /// <summary>A price-field restriction prevents native validation; cleanup affects only the owned restriction.</summary>
    [Test]
    procedure UpdatePrice_RestrictedField_PreservesPrice()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        FieldAccess: TestPage "Field Accesses ori";
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        // Reuse a row left by an earlier run (same user, table and field) instead of inserting a duplicate key.
        GlobalLanguage(1033);
        FieldAccess.OpenEdit();
        FieldAccess.CurrentUserName.SetValue(CurrentUserBufferName());
        FieldAccess.Filter.SetFilter("Table No.", Format(Database::Item));
        FieldAccess.Filter.SetFilter("Field No.", Format(Item.FieldNo("Unit Price")));
        if not FieldAccess.First() then begin
            FieldAccess.New();
            FieldAccess."Table No.".SetValue(Database::Item);
            FieldAccess."Field No.".SetValue(Item.FieldNo("Unit Price"));
        end;
        FieldAccess."Restriction Type".SetValue('Write');
        FieldAccess.Close();
        GlobalLanguage(SessionLanguageId);
        Request.Add('unitPrice', 99);
        InitArgument(TempArgument, Item."No.", Request);
        Commit();
        VerifyRefusedBilingual(TempArgument, 'PermissionDenied', 'unitPrice', '99', 'Permission denied');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Restricted field unchanged.');
        GlobalLanguage(1033);
        FieldAccess.OpenEdit();
        FieldAccess.CurrentUserName.SetValue(CurrentUserBufferName());
        FieldAccess.Filter.SetFilter("Table No.", Format(Database::Item));
        FieldAccess.Filter.SetFilter("Field No.", Format(Item.FieldNo("Unit Price")));
        Assert.IsTrue(FieldAccess.First(), 'Owned restriction found.');
        FieldAccess."Restriction Type".SetValue('None');
        FieldAccess.Close();
        GlobalLanguage(SessionLanguageId);
    end;

    /// <summary>Blocked item needs explicit opt-in, which still uses native Validate.</summary>
    [Test]
    procedure UpdatePrice_Blocked_RequiresExplicitOptIn()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Item.Validate(Blocked, true);
        Item.Modify(true);
        Request.Add('unitPrice', 20);
        InitArgument(TempArgument, Item."No.", Request);
        Commit();
        VerifyRefused(TempArgument, 'PreconditionFailed', 'allowBlocked', 'blocked');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'No implicit blocked-item update.');
        Request.Add('allowBlocked', true);
        InitArgument(TempArgument, Item."No.", Request);
        PriceWrite.UpdatePrice(TempArgument);
        Item.Get(Item."No.");
        Assert.AreEqual(20, Item."Unit Price", 'Explicit intended blocked-item update.');
    end;

    /// <summary>MissingPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_MissingPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{}');
    end;

    /// <summary>NullPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_NullPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":null}');
    end;

    /// <summary>BooleanPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_BooleanPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":true}');
    end;

    /// <summary>ObjectPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_ObjectPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":{}}');
    end;

    /// <summary>ArrayPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_ArrayPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":[]}');
    end;

    /// <summary>MalformedPrice refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_MalformedPrice_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":"1,2"}');
    end;

    /// <summary>NullOptIn refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_NullOptIn_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":99,"allowBlocked":null}');
    end;

    /// <summary>StringOptIn refuses without a stored change.</summary>
    [Test]
    procedure UpdatePrice_StringOptIn_ReturnsError()
    begin
        InitializeLanguage();
        VerifyMalformed('{"unitPrice":99,"allowBlocked":"true"}');
    end;

    /// <summary>NoSelection refuses before modification.</summary>
    [Test]
    procedure UpdatePrice_NoSelection_Refuses()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Request.ReadFrom('{"unitPrice":99}');
        InitArgument(TempArgument, '', Request);
        Commit();
        VerifyRefused(TempArgument, 'MissingParameter', 'itemNo', 'exactly one item');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Refusal preserves stored price.');
    end;

    /// <summary>BlankIdentifier refuses before modification.</summary>
    [Test]
    procedure UpdatePrice_BlankIdentifier_Refuses()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Request.ReadFrom('{"unitPrice":99,"itemNo":""}');
        InitArgument(TempArgument, '', Request);
        Commit();
        VerifyRefused(TempArgument, 'InvalidParameterFormat', 'itemNo', 'nonempty text');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Refusal preserves stored price.');
    end;

    /// <summary>UnknownField refuses before modification.</summary>
    [Test]
    procedure UpdatePrice_UnknownField_Refuses()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Request.ReadFrom('{"unitPrice":99,"unitCost":44}');
        InitArgument(TempArgument, Item."No.", Request);
        Commit();
        VerifyRefused(TempArgument, 'UnknownParameter', 'unitCost', 'Unsupported price parameter');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Refusal preserves stored price.');
    end;

    /// <summary>PriceList refuses before modification.</summary>
    [Test]
    procedure UpdatePrice_PriceList_Refuses()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateItem(Item);
        Request.ReadFrom('{"unitPrice":99,"priceListCode":"NEW"}');
        InitArgument(TempArgument, Item."No.", Request);
        Commit();
        VerifyRefused(TempArgument, 'UnknownParameter', 'priceListCode', 'Unsupported price parameter');
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Refusal preserves stored price.');
    end;

    /// <summary>The blocked-item refusal is translated and preserves the native field without changing the request key.</summary>
    [Test]
    procedure UpdatePrice_BlockedIcelandic_PreservesValue()
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Refusal: Text;
        PreviousValue: Decimal;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        CreateItem(Item);
        PreviousValue := Item."Unit Price";
        Item.Validate(Blocked, true);
        Item.Modify(true);
        Request.Add('unitPrice', 99);
        InitArgument(TempArgument, Item."No.", Request);
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(PreviousLanguage);
        Refusal := ResponseText(TempArgument.GetResponseJson(), 'error');
        Assert.AreEqual('Vara ' + Item."No." + ' er lokuð. Stilltu allowBlocked=true aðeins ef breyting á lokaðri vöru er fyrirhuguð.', Refusal, 'Native refusal is entirely Icelandic apart from the invariant request key.');
        Item.Get(Item."No.");
        Assert.AreEqual(PreviousValue, Item."Unit Price", 'Translated refusal does not change the stored value.');
    end;

    /// <summary>A negative number is refused with a typed error and the stored price stays (#349).</summary>
    [Test]
    procedure UpdatePrice_NegativeNumber_RefusesWithoutWrites()
    begin
        InitializeLanguage();
        VerifyNegative('{"unitPrice":-1}', '-1', 1033);
    end;

    /// <summary>A negative invariant decimal text is refused like a number (#349).</summary>
    [Test]
    procedure UpdatePrice_NegativeText_RefusesWithoutWrites()
    begin
        InitializeLanguage();
        VerifyNegative('{"unitPrice":"-1"}', '-1', 1033);
    end;

    /// <summary>The smallest step below zero is refused (#349).</summary>
    [Test]
    procedure UpdatePrice_SmallNegative_RefusesWithoutWrites()
    begin
        InitializeLanguage();
        VerifyNegative('{"unitPrice":-0.01}', '-0.01', 1033);
    end;

    /// <summary>The refusal and next step are Icelandic in an Icelandic session (#349).</summary>
    [Test]
    procedure UpdatePrice_NegativeIcelandic_ReturnsTranslatedRefusal()
    begin
        InitializeLanguage();
        VerifyNegative('{"unitPrice":-1}', '-1', 1039);
    end;

    /// <summary>The price check runs before the item lookup, and gives the same answer with Omit Commit (#349).</summary>
    [Test]
    procedure UpdatePrice_NegativeUnknownItemOmitCommit_RefusesPrice()
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        Request.ReadFrom('{"unitPrice":-1,"itemNo":"NO-SUCH-ITEM-349"}');
        InitArgument(TempArgument, '', Request);
        TempArgument."Omit Commit" := true;
        PriceWrite.UpdatePrice(TempArgument);
        AssertText(TempArgument.GetResponseJson(), 'code', 'InvalidParameter');
        AssertText(TempArgument.GetResponseJson(), 'parameter', 'unitPrice');
    end;

    /// <summary>Help states the lower limit and declares the refusal (#349).</summary>
    [Test]
    procedure UpdatePrice_Help_DeclaresNegativePriceRefusal()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        Serialized: Text;
    begin
        InitializeLanguage();
        ContractMgt.GetContract("Message Type ori"::"Inventory.Price.Update", Contract);
        Contract.Get('errors', Token);
        Token.WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('unitPrice is below zero.'), 'Error row for a negative price.');
        Contract.WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('It must be zero or more.'), 'Parameter states the lower limit.');
    end;

    local procedure VerifyNegative(JsonText: Text; ExpectedReceived: Text; LanguageId: Integer)
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Response: JsonObject;
        PreviousLanguage: Integer;
    begin
        CreateItem(Item);
        Request.ReadFrom(JsonText);
        InitArgument(TempArgument, Item."No.", Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(PreviousLanguage);
        Response := TempArgument.GetResponseJson();
        AssertText(Response, 'status', 'Error');
        AssertText(Response, 'code', 'InvalidParameter');
        AssertText(Response, 'parameter', 'unitPrice');
        AssertText(Response, 'received', ExpectedReceived);
        AssertText(Response, 'expected', '>= 0');
        if LanguageId = 1039 then begin
            AssertText(Response, 'error', 'unitPrice er undir núlli.');
            AssertText(Response, 'nextStep', 'Sendu unitPrice sem núll eða meira.');
        end else begin
            AssertText(Response, 'error', 'unitPrice is below zero.');
            AssertText(Response, 'nextStep', 'Send unitPrice as zero or more.');
        end;
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Refusal preserves the stored price.');
    end;

    local procedure AssertText(Response: JsonObject; Name: Text; Expected: Text)
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(Name, Token), Name + ' is missing.');
        Assert.AreEqual(Expected, Token.AsValue().AsText(), Name);
    end;

    local procedure VerifyMalformed(JsonText: Text)
    var
        Item: Record Item;
        TempArgument: Record "Message Argument ori" temporary;
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ErrorEntry: JsonObject;
        Errors: JsonArray;
        ErrorToken: JsonToken;
        ErrorCode: Text;
        Declared: Boolean;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        CreateItem(Item);
        Request.ReadFrom(JsonText);
        InitArgument(TempArgument, Item."No.", Request);
        PriceWrite.UpdatePrice(TempArgument);
        Response := TempArgument.GetResponseJson();
        Assert.IsTrue(Response.Get('status', Token), 'Error response exists.');
        Assert.AreEqual('Error', Token.AsValue().AsText(), 'Malformed request refused.');
        Response.Get('code', Token);
        ErrorCode := Token.AsValue().AsText();
        ContractMgt.GetContract("Message Type ori"::"Inventory.Price.Update", Contract);
        Contract.Get('errors', Token);
        Errors := Token.AsArray();
        foreach ErrorToken in Errors do begin
            ErrorEntry := ErrorToken.AsObject();
            if ErrorEntry.Get('code', Token) then
                Declared := Declared or (Token.AsValue().AsText() = ErrorCode);
        end;
        Assert.IsTrue(Declared, 'Registered Help must declare the actual native input error: ' + ErrorCode);
        Item.Get(Item."No.");
        Assert.AreEqual(10, Item."Unit Price", 'Invalid input preserves the price.');
    end;

    /// <summary>Name the Foundation field-access user buffer shows for the current user: Full Name, else User Name.</summary>
    local procedure CurrentUserBufferName(): Text[250]
    var
        User: Record User;
    begin
        User.Get(UserSecurityId());
        if User."Full Name" <> '' then
            exit(CopyStr(User."Full Name", 1, 250));
        exit(CopyStr(User."User Name", 1, 250));
    end;

    local procedure CreateItem(var Item: Record Item)
    begin
        LibraryInventory.CreateItem(Item);
        Item.Validate("Unit Price", 10);
        Item.Modify(true);
    end;

    local procedure InitArgument(var TempArgument: Record "Message Argument ori" temporary; ItemNo: Code[20]; Request: JsonObject)
    begin
        Clear(TempArgument);
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := ItemNo;
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
    end;

    local procedure InitializeLanguage()
    begin
        // A failed test skips its own restore, so every test starts in the language of the test session.
        if SessionLanguageId = 0 then
            SessionLanguageId := GlobalLanguage();
        GlobalLanguage(SessionLanguageId);
    end;

    local procedure EnglishView(var Item: Record Item) View: Text
    var
        SessionLanguage: Integer;
    begin
        // A table view takes English field names; GetView(true) returns the captions of the current language.
        SessionLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        View := Item.GetView(true);
        GlobalLanguage(SessionLanguage);
    end;

    /// <summary>Issue 347 AC1: no selection key and a blank subject answer MissingParameter, also when unitPrice is malformed.</summary>
    [Test]
    procedure Issue347_NoSelection_IsMissingParameter()
    var
        Item: Record Item;
    begin
        InitializeLanguage();
        ContractLibrary.EnableItemPrice();
        CreateItem(Item);
        VerifyDispatched('', '{}', 'MissingParameter', 'itemNo', '<missing>');
        VerifyDispatched('', '{"unitPrice":99}', 'MissingParameter', 'itemNo', '<missing>');
        VerifyDispatched('', '{"unitPrice":"abc"}', 'MissingParameter', 'itemNo', '<missing>');
        VerifyDispatched('   ', '{"unitPrice":99}', 'MissingParameter', 'itemNo', '<missing>');
        VerifyPrice(Item."No.", 10);
    end;

    /// <summary>Issue 347: a selection key that is null, blank or not text is named, also next to a valid subject.</summary>
    [Test]
    procedure Issue347_BlankSelectionKey_IsInvalidParameterFormat()
    var
        Item: Record Item;
    begin
        InitializeLanguage();
        ContractLibrary.EnableItemPrice();
        CreateItem(Item);
        VerifyDispatched('', '{"unitPrice":99,"itemNo":null}', 'InvalidParameterFormat', 'itemNo', 'null');
        VerifyDispatched('', '{"unitPrice":99,"itemNo":""}', 'InvalidParameterFormat', 'itemNo', '""');
        VerifyDispatched('', '{"unitPrice":99,"itemNo":5}', 'InvalidParameterFormat', 'itemNo', '5');
        VerifyDispatched('', '{"unitPrice":99,"systemId":null}', 'InvalidParameterFormat', 'systemId', 'null');
        VerifyDispatched(Item."No.", '{"unitPrice":99,"tableView":"  "}', 'InvalidParameterFormat', 'tableView', '"  "');
        VerifyDispatched(Item."No.", '{"unitPrice":99,"tableView":["x"]}', 'InvalidParameterFormat', 'tableView', '["x"]');
        VerifyPrice(Item."No.", 10);
    end;

    /// <summary>Issue 347: several items, a blocked item and an unsupported key are coded refusals that change nothing.</summary>
    [Test]
    procedure Issue347_AmbiguousBlockedUnknown_AreCoded()
    var
        Item: Record Item;
        OtherItem: Record Item;
        Request: JsonObject;
        RequestText: Text;
        TableView: Text;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        ContractLibrary.EnableItemPrice();
        ClearFieldAccess();
        CreateItem(Item);
        CreateItem(OtherItem);
        OtherItem.Validate(Blocked, true);
        OtherItem.Modify(true);
        VerifyDispatched(Item."No.", '{"unitPrice":99,"unitCost":44}', 'UnknownParameter', 'unitCost', '44');
        VerifyDispatched(OtherItem."No.", '{"unitPrice":99}', 'PreconditionFailed', 'allowBlocked', 'false');
        VerifyDispatched(OtherItem."No.", '{"unitPrice":99,"allowBlocked":false}', 'PreconditionFailed', 'allowBlocked', 'false');
        OtherItem.SetFilter("No.", '%1|%2', Item."No.", OtherItem."No.");
        // The view carries field captions, so it is written in English in any session language.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        TableView := OtherItem.GetView(true);
        GlobalLanguage(PreviousLanguage);
        Request.Add('tableView', TableView);
        Request.Add('unitPrice', 99);
        Request.WriteTo(RequestText);
        VerifyDispatched('', RequestText, 'AmbiguousRecord', 'itemNo', TableView);
        VerifyPrice(Item."No.", 10);
        VerifyPrice(OtherItem."No.", 10);
    end;

    /// <summary>Issue 438: allowBlocked sent as null or an empty string is a missing parameter in both languages, and the price stays.</summary>
    [Test]
    procedure Issue438_NullOrEmptyAllowBlocked_IsMissingParameter()
    var
        Item: Record Item;
    begin
        InitializeLanguage();
        ContractLibrary.EnableItemPrice();
        CreateItem(Item);
        VerifyDispatched(Item."No.", '{"unitPrice":99,"allowBlocked":null}', 'MissingParameter', 'allowBlocked', '');
        VerifyDispatched(Item."No.", '{"unitPrice":99,"allowBlocked":""}', 'MissingParameter', 'allowBlocked', '');
        VerifyPrice(Item."No.", 10);
    end;

    /// <summary>Issue 438: help declares the refusal of null and an empty string, and keeps the row for other values that are not a Boolean.</summary>
    [Test]
    procedure Issue438_Help_DeclaresNullAndEmptyAllowBlocked()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        Serialized: Text;
    begin
        InitializeLanguage();
        ContractMgt.GetContract("Message Type ori"::"Inventory.Price.Update", Contract);
        Contract.Get('errors', Token);
        Assert.AreEqual(1, CountErrorRows(Token.AsArray(), 'MissingParameter', 'allowBlocked is sent as null or an empty string.', 'Send allowBlocked as true or false, or leave it out.'), 'One row for null and an empty string.');
        Assert.AreEqual(1, CountErrorRows(Token.AsArray(), 'InvalidParameterFormat', 'allowBlocked is not a Boolean', 'JSON true or false for allowBlocked'), 'One row for other values.');
        Contract.Get('parameters', Token);
        Token.WriteTo(Serialized);
        Assert.IsTrue(Serialized.Contains('default false when the key is left out. null and an empty string are refused.'), 'The parameter text names both values.');
    end;

    local procedure CountErrorRows(Errors: JsonArray; Code: Text; Condition: Text; Fix: Text) Rows: Integer
    var
        ErrorEntry: JsonToken;
        Serialized: Text;
    begin
        foreach ErrorEntry in Errors do
            if ResponseText(ErrorEntry.AsObject(), 'code') = Code then begin
                ErrorEntry.WriteTo(Serialized);
                if Serialized.Contains(Condition) and Serialized.Contains(Fix) then
                    Rows += 1;
            end;
    end;

    /// <summary>
    /// Removes the current user's field restrictions. The page in the restricted-field test leaves a row for all tables
    /// behind for the rest of this codeunit, and it closes every item field. Test isolation restores the rows.
    /// </summary>
    local procedure ClearFieldAccess()
    var
        FieldAccess: RecordRef;
    begin
        FieldAccess.Open(10077889); // Field Access ori is internal to Foundation.
        FieldAccess.Field(1).SetRange(UserSecurityId());
        FieldAccess.DeleteAll(false);
        FieldAccess.Close();
    end;

    local procedure VerifyDispatched(Subject: Text[250]; RequestText: Text; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text)
    begin
        Helper.VerifyRefusal("Message Type ori"::"Inventory.Price.Update", Subject, RequestText, ExpectedCode, ExpectedParameter, ExpectedReceived);
    end;

    local procedure VerifyPrice(ItemNo: Code[20]; ExpectedPrice: Decimal)
    var
        Item: Record Item;
    begin
        Item.Get(ItemNo);
        Assert.AreEqual(ExpectedPrice, Item."Unit Price", 'A refusal leaves the price unchanged.');
    end;

    /// <summary>Runs the update in English and checks that the refusal is an answer with a next step, not a raised error.</summary>
    local procedure VerifyRefused(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text; ExpectedParameter: Text; ExpectedText: Text)
    var
        Response: JsonObject;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(PreviousLanguage);
        Response := TempArgument.GetResponseJson();
        Assert.AreEqual('Error', ResponseText(Response, 'status'), 'The request is refused.');
        Assert.AreEqual(ExpectedCode, ResponseText(Response, 'code'), 'code');
        Assert.AreEqual(ExpectedParameter, ResponseText(Response, 'parameter'), 'parameter');
        Assert.IsTrue(ResponseText(Response, 'error').Contains(ExpectedText), 'The refusal keeps its text: ' + ResponseText(Response, 'error'));
        Assert.AreNotEqual('', ResponseText(Response, 'nextStep'), 'nextStep');
    end;

    // Runs the same refusal in English and Icelandic: same code, parameter and received value, translated error and next step.
    local procedure VerifyRefusedBilingual(var TempArgument: Record "Message Argument ori" temporary; ExpectedCode: Text; ExpectedParameter: Text; ExpectedReceived: Text; ExpectedText: Text)
    var
        English: JsonObject;
        Icelandic: JsonObject;
        Request: JsonObject;
        ItemNo: Code[20];
        PreviousLanguage: Integer;
    begin
        Request := TempArgument.GetRequestJson();
        ItemNo := CopyStr(TempArgument.Subject, 1, MaxStrLen(ItemNo));
        VerifyRefused(TempArgument, ExpectedCode, ExpectedParameter, ExpectedText);
        English := TempArgument.GetResponseJson();
        // An argument keeps the errors it has answered, so each language gets its own.
        InitArgument(TempArgument, ItemNo, Request);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(PreviousLanguage);
        Icelandic := TempArgument.GetResponseJson();
        Assert.AreEqual('Error', ResponseText(Icelandic, 'status'), 'The request is refused in Icelandic.');
        Assert.AreEqual(ExpectedCode, ResponseText(Icelandic, 'code'), 'code in Icelandic');
        Assert.AreEqual(ExpectedParameter, ResponseText(Icelandic, 'parameter'), 'parameter in Icelandic');
        Assert.AreEqual(ExpectedReceived, ResponseText(English, 'received'), 'received');
        Assert.AreEqual(ExpectedReceived, ResponseText(Icelandic, 'received'), 'received in Icelandic');
        Assert.AreNotEqual('', ResponseText(Icelandic, 'nextStep'), 'nextStep in Icelandic');
        Assert.AreNotEqual(ResponseText(English, 'error'), ResponseText(Icelandic, 'error'), 'The error text is translated.');
        Assert.AreNotEqual(ResponseText(English, 'nextStep'), ResponseText(Icelandic, 'nextStep'), 'The next step is translated.');
    end;

    local procedure ResponseText(Response: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(Name, Token) then
            exit(Token.AsValue().AsText());
        exit('');
    end;
}
