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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('exactly one item');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('Permission denied');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('blocked');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('exactly one item');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('nonempty text');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('Unsupported price parameter');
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
        // The refusal wording under test is English.
        GlobalLanguage(1033);
        asserterror PriceWrite.UpdatePrice(TempArgument);
        GlobalLanguage(SessionLanguageId);
        Assert.ExpectedError('Unsupported price parameter');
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
        asserterror PriceWrite.UpdatePrice(TempArgument);
        Refusal := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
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
}
