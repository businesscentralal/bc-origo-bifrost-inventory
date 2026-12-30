namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.Asset;
using Microsoft.Pricing.PriceList;
using Microsoft.Projects.Resources.Resource;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;
using System.Utilities;

/// <summary>Issue 361: Price.List.Set names an unknown product number and writes nothing.</summary>
codeunit 97926 "Price List Product Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Inventory: Codeunit "Library - Inventory";
        Library: Codeunit "Inventory Test Library ori";
        PriceFeature: Codeunit "Price Feature Handler ori";
        PriceFeatureBound: Boolean;

    /// <summary>An unknown item number.</summary>
    [Test]
    procedure Issue361_UnknownItem_IsRecordNotFound()
    begin
        VerifyUnknownOnNewList('Item', "Price Asset Type"::Item);
    end;

    /// <summary>An unknown resource number.</summary>
    [Test]
    procedure Issue361_UnknownResource_IsRecordNotFound()
    begin
        VerifyUnknownOnNewList('Resource', "Price Asset Type"::Resource);
    end;

    /// <summary>An unknown resource group number.</summary>
    [Test]
    procedure Issue361_UnknownResourceGroup_IsRecordNotFound()
    begin
        VerifyUnknownOnNewList('Resource Group', "Price Asset Type"::"Resource Group");
    end;

    /// <summary>An unknown item discount group.</summary>
    [Test]
    procedure Issue361_UnknownItemDiscountGroup_IsRecordNotFound()
    begin
        VerifyUnknownOnNewList('Item Discount Group', "Price Asset Type"::"Item Discount Group");
    end;

    /// <summary>An unknown G/L account.</summary>
    [Test]
    procedure Issue361_UnknownGLAccount_IsRecordNotFound()
    begin
        VerifyUnknownOnNewList('G/L Account', "Price Asset Type"::"G/L Account");
    end;

    /// <summary>A new line without assetType is checked as an item, also when a resource has the number.</summary>
    [Test]
    procedure Issue361_NewLineWithoutType_IsCheckedAsItem()
    var
        Resource: Record Resource;
    begin
        // Issue #361 ruling 1 | Time: independent | Risk: None.
        Initialize();
        Resource."No." := NewCode('RS');
        Resource.Insert();
        VerifyRefused(NewCode('PL'), 'Sales', LineOf('', Resource."No."), Resource."No.", "Price Asset Type"::Item);
    end;

    /// <summary>Known numbers of all five types are still accepted.</summary>
    [Test]
    procedure Issue361_KnownNumberOfEachType_IsAccepted()
    var
        GLAccount: Record "G/L Account";
        Item: Record Item;
        ItemDiscountGroup: Record "Item Discount Group";
        Line: Record "Price List Line";
        Resource: Record Resource;
        ResourceGroup: Record "Resource Group";
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Issue #361 ruling 1 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        Resource."No." := NewCode('RS');
        Resource.Insert();
        ResourceGroup."No." := NewCode('RG');
        ResourceGroup.Insert();
        ItemDiscountGroup.Code := NewCode('DG');
        ItemDiscountGroup.Insert();
        GLAccount."No." := NewCode('GL');
        GLAccount.Insert();
        ListCode := NewCode('PL');
        // Lower case: the number is matched like Business Central matches a code.
        AddLine(Lines, 10000, 'Item', LowerCase(Item."No."));
        AddLine(Lines, 20000, 'Resource', Resource."No.");
        AddLine(Lines, 30000, 'Resource Group', ResourceGroup."No.");
        AddLine(Lines, 40000, 'Item Discount Group', ItemDiscountGroup.Code);
        AddLine(Lines, 50000, 'G/L Account', GLAccount."No.");
        AssertSuccess(CallSet(ListCode, 'Sales', Lines, GlobalLanguage()));
        Line.SetRange("Price List Code", ListCode);
        Assert.RecordCount(Line, 5);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Item."No.", Line."Product No.", 'The item number is stored.');
        Line.Get(ListCode, 50000);
        Assert.AreEqual(GLAccount."No.", Line."Product No.", 'The account number is stored.');
    end;

    /// <summary>One wrong line refuses the whole call; header and lines of the existing list stay as they were.</summary>
    [Test]
    procedure Issue361_OneWrongLine_LeavesExistingListUnchanged()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Lines: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        ListCode: Code[20];
        UnknownNo: Code[20];
    begin
        // Issue #361 rulings 2 and 4 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Purchase', 'Item', Item."No.");
        UnknownNo := NewCode('NO');
        AddLine(Lines, 10000, 'Item', Item."No.");
        SetPrice(Lines, 0, 99);
        AddLine(Lines, 20000, 'Item', UnknownNo);
        Request := RequestOf(ListCode, 'Purchase', Lines);
        Request.Add('description', 'Must not be written');
        Response := Call(Request, GlobalLanguage());
        AssertRefusal(Response, 20000, UnknownNo, "Price Asset Type"::Item);
        Header.Get(ListCode);
        Assert.AreNotEqual('Must not be written', Header.Description, 'The header is unchanged.');
        Line.SetRange("Price List Code", ListCode);
        Assert.RecordCount(Line, 1);
        Line.FindFirst();
        Assert.AreEqual(10, Line."Direct Unit Cost", 'The valid line is unchanged.');
    end;

    /// <summary>The first of several wrong lines is named.</summary>
    [Test]
    procedure Issue361_SeveralWrongLines_FirstIsNamed()
    var
        Header: Record "Price List Header";
        Lines: JsonArray;
        ListCode: Code[20];
        FirstNo: Code[20];
    begin
        // Issue #361 ruling 4 | Time: independent | Risk: None.
        Initialize();
        ListCode := NewCode('PL');
        FirstNo := NewCode('NO');
        AddLine(Lines, 30000, 'Resource', FirstNo);
        AddLine(Lines, 10000, 'Item', NewCode('NO'));
        AssertRefusal(CallSet(ListCode, 'Sales', Lines, GlobalLanguage()), 30000, FirstNo, "Price Asset Type"::Resource);
        Assert.IsFalse(Header.Get(ListCode), 'No price list is created.');
    end;

    /// <summary>Without assetType the type of the existing line decides, also when an item has the number.</summary>
    [Test]
    procedure Issue361_ExistingLineWithoutType_UsesTypeOfLine()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        Resource: Record Resource;
        SecondResource: Record Resource;
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Issue #361 ruling 1 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        Resource."No." := NewCode('RS');
        Resource.Insert();
        SecondResource."No." := NewCode('RS');
        SecondResource.Insert();
        ListCode := CreateList('Sales', 'Resource', Resource."No.");
        VerifyRefused(ListCode, 'Sales', LineOf('', Item."No."), Item."No.", "Price Asset Type"::Resource);
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Resource."No.", Line."Product No.", 'The refused call leaves the line unchanged.');
        Assert.AreEqual(Line."Asset Type"::Resource, Line."Asset Type", 'The refused call leaves the type unchanged.');
        AddLine(Lines, 10000, '', SecondResource."No.");
        AssertSuccess(CallSet(ListCode, 'Sales', Lines, GlobalLanguage()));
        Line.Get(ListCode, 10000);
        Assert.AreEqual(SecondResource."No.", Line."Product No.", 'A known number of the same type is written.');
        Assert.AreEqual(Line."Asset Type"::Resource, Line."Asset Type", 'The type of the line is kept.');
    end;

    /// <summary>A changed type checks the unchanged number against the new type.</summary>
    [Test]
    procedure Issue361_ChangedTypeWithSameNumber_IsChecked()
    var
        Item: Record Item;
        Line: Record "Price List Line";
        ListCode: Code[20];
    begin
        // Issue #361 ruling 1 | Time: independent | Risk: None.
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := CreateList('Sales', 'Item', Item."No.");
        VerifyRefused(ListCode, 'Sales', LineOf('G/L Account', Item."No."), Item."No.", "Price Asset Type"::"G/L Account");
        Line.Get(ListCode, 10000);
        Assert.AreEqual(Line."Asset Type"::Item, Line."Asset Type", 'The type is unchanged.');
        Assert.AreEqual(Item."No.", Line."Product No.", 'The number is unchanged.');
    end;

    /// <summary>A new price on an unchanged line does not check the product again, as before.</summary>
    [Test]
    procedure Issue361_UnchangedProduct_IsNotCheckedAgain()
    var
        Resource: Record Resource;
        Line: Record "Price List Line";
        Lines: JsonArray;
        ListCode: Code[20];
    begin
        // Issue #361 | Time: independent | Risk: None.
        Initialize();
        Resource."No." := NewCode('RS');
        Resource.Insert();
        ListCode := CreateList('Sales', 'Resource', Resource."No.");
        Resource.Delete();
        AddLine(Lines, 10000, 'Resource', Resource."No.");
        SetPrice(Lines, 0, 12);
        AssertSuccess(CallSet(ListCode, 'Sales', Lines, GlobalLanguage()));
        Line.Get(ListCode, 10000);
        Assert.AreEqual(12, Line."Unit Price", 'The price is written.');
    end;

    /// <summary>The refusal and its next step are translated.</summary>
    [Test]
    procedure Issue361_EnglishAndIcelandic_AreDifferent()
    var
        ResponseEn: JsonObject;
        ResponseIs: JsonObject;
        Lines: JsonArray;
        UnknownNo: Code[20];
    begin
        // Issue #361 ruling 3 | Time: independent | Risk: None.
        Initialize();
        UnknownNo := NewCode('NO');
        AddLine(Lines, 10000, 'Item', UnknownNo);
        ResponseEn := CallSet(NewCode('PL'), 'Sales', Lines, 1033);
        ResponseIs := CallSet(NewCode('PL'), 'Sales', Lines, 1039);
        AssertCodedFields(ResponseEn, UnknownNo);
        AssertCodedFields(ResponseIs, UnknownNo);
        Assert.AreNotEqual(TextField(ResponseEn, 'error'), TextField(ResponseIs, 'error'), 'The refusal is translated.');
        Assert.AreNotEqual(TextField(ResponseEn, 'nextStep'), TextField(ResponseIs, 'nextStep'), 'The next step is translated.');
    end;

    /// <summary>A caller who only reads the products gets the same refusal and can still write a valid list.</summary>
    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Issue361_RestrictedCaller_IsRefusedAndCanWrite()
    var
        Item: Record Item;
        Header: Record "Price List Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Lines: JsonArray;
        Refused: JsonObject;
        Written: JsonObject;
        ListCode: Code[20];
        UnknownNo: Code[20];
        MayWriteItem: Boolean;
        Exists: Boolean;
    begin
        // Issue #361 | Time: independent | Risk: effective native permissions, restored before assertions.
        LowerPermissions.SetOutsideO365Scope();
        Initialize();
        Inventory.CreateItem(Item);
        ListCode := NewCode('PL');
        UnknownNo := NewCode('NO');
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Price Prod User');
        LowerPermissions.AddPermissionSet('Inv Feature Status');
        MayWriteItem := Item.WritePermission();
        AddLine(Lines, 10000, 'Item', UnknownNo);
        Refused := Library.ExecuteType("Message Type ori"::"Price.List.Set", '', RequestOf(ListCode, 'Sales', Lines), true);
        Exists := Header.Get(ListCode);
        Clear(Lines);
        AddLine(Lines, 10000, 'Item', Item."No.");
        Written := Library.ExecuteType("Message Type ori"::"Price.List.Set", '', RequestOf(ListCode, 'Sales', Lines), true);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsFalse(MayWriteItem, 'The caller only reads items.');
        AssertCodedFields(Refused, UnknownNo);
        Assert.IsFalse(Exists, 'No price list is created.');
        AssertSuccess(Written);
    end;

    /// <summary>The Set help lists the refusal with its own cause and next step.</summary>
    [Test]
    procedure Issue361_SetHelp_DescribesUnknownProduct()
    var
        SetImpl: Codeunit "Price List Set Impl ori";
        Errors: JsonArray;
        Entry: JsonToken;
        Found: Boolean;
    begin
        // Issue #361 | Time: independent | Risk: None.
        SetImpl.GetErrors(Errors);
        foreach Entry in Errors do
            if TextField(Entry.AsObject(), 'code') = 'RecordNotFound' then begin
                // The other causes are an unknown staged file (#417) and an unknown sourceNo (#409).
                Assert.IsTrue(Format(Entry).Contains('productNo') or Format(Entry).Contains('stagingId') or Format(Entry).Contains('sourceNo'), Format(Entry));
                Found := Found or Format(Entry).Contains('productNo');
            end;
        Assert.IsTrue(Found, 'RecordNotFound is described for productNo.');
    end;

    local procedure VerifyUnknownOnNewList(TypeName: Text; AssetType: Enum "Price Asset Type")
    var
        UnknownNo: Code[20];
    begin
        // Issue #361 rulings 1 to 3 | Time: independent | Risk: None.
        Initialize();
        UnknownNo := NewCode('NO');
        VerifyRefused(NewCode('PL'), 'Sales', LineOf(TypeName, UnknownNo), UnknownNo, AssetType);
        VerifyRefused(NewCode('PL'), 'Purchase', LineOf(TypeName, UnknownNo), UnknownNo, AssetType);
    end;

    local procedure VerifyRefused(ListCode: Code[20]; PriceType: Text; LineRequest: JsonObject; UnknownNo: Code[20]; AssetType: Enum "Price Asset Type")
    var
        Header: Record "Price List Header";
        Line: Record "Price List Line";
        Lines: JsonArray;
        Existed: Boolean;
        LineCount: Integer;
    begin
        Existed := Header.Get(ListCode);
        Line.SetRange("Price List Code", ListCode);
        LineCount := Line.Count();
        Lines.Add(LineRequest);
        AssertRefusal(CallSet(ListCode, PriceType, Lines, GlobalLanguage()), 10000, UnknownNo, AssetType);
        Assert.AreEqual(Existed, Header.Get(ListCode), 'The refused call neither creates nor removes the list.');
        Assert.RecordCount(Line, LineCount);
    end;

    local procedure CreateList(PriceType: Text; TypeName: Text; ProductNo: Code[20]) ListCode: Code[20]
    var
        Lines: JsonArray;
    begin
        ListCode := NewCode('PL');
        AddLine(Lines, 10000, TypeName, ProductNo);
        AssertSuccess(CallSet(ListCode, PriceType, Lines, GlobalLanguage()));
    end;

    local procedure Initialize()
    begin
        Library.Initialize();
        Library.EnableItemPrice();
        // Price.List.Set needs the one-way price list feature (#392). The tests never turn it on; one binding answers for it.
        if not PriceFeatureBound then
            PriceFeatureBound := BindSubscription(PriceFeature);
        PriceFeature.SetEnabled(true);
    end;

    local procedure NewCode(Prefix: Text): Code[20]
    begin
        exit(CopyStr(Prefix + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;

    local procedure LineOf(TypeName: Text; ProductNo: Text): JsonObject
    var
        Lines: JsonArray;
        Token: JsonToken;
    begin
        AddLine(Lines, 10000, TypeName, ProductNo);
        Lines.Get(0, Token);
        exit(Token.AsObject());
    end;

    local procedure AddLine(var Lines: JsonArray; LineNo: Integer; TypeName: Text; ProductNo: Text)
    var
        LineRequest: JsonObject;
    begin
        LineRequest.Add('lineNo', LineNo);
        if TypeName <> '' then
            LineRequest.Add('assetType', TypeName);
        LineRequest.Add('productNo', ProductNo);
        // Business Central allows only a discount on an item discount group.
        if TypeName <> 'Item Discount Group' then
            LineRequest.Add('unitPrice', 10);
        Lines.Add(LineRequest);
    end;

    local procedure SetPrice(var Lines: JsonArray; Index: Integer; Price: Decimal)
    var
        Token: JsonToken;
    begin
        Lines.Get(Index, Token);
        Token.AsObject().Replace('unitPrice', Price);
    end;

    local procedure RequestOf(ListCode: Code[20]; PriceType: Text; Lines: JsonArray) Request: JsonObject
    begin
        Request.Add('code', ListCode);
        Request.Add('priceType', PriceType);
        Request.Add('lines', Lines);
    end;

    local procedure CallSet(ListCode: Code[20]; PriceType: Text; Lines: JsonArray; LanguageId: Integer): JsonObject
    begin
        exit(Call(RequestOf(ListCode, PriceType, Lines), LanguageId));
    end;

    local procedure Call(Request: JsonObject; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        ResponseBlob: Codeunit "Temp Blob";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseStream: InStream;
        RequestText: Text;
        ResponseText: Text;
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseType: Text[100];
        ResponseTime: Duration;
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess("Message Type ori"::"Price.List.Set", "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseBlob, ResponseType, ResponseTime, true);
        ResponseBlob.CreateInStream(ResponseStream, TextEncoding::UTF8);
        ResponseContent.Read(ResponseStream);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        Assert.AreEqual('Success', TextField(Response, 'status'), Format(Response));
    end;

    local procedure AssertRefusal(Response: JsonObject; LineNo: Integer; UnknownNo: Code[20]; AssetType: Enum "Price Asset Type")
    var
        ErrorText: Text;
    begin
        AssertCodedFields(Response, UnknownNo);
        ErrorText := TextField(Response, 'error');
        Assert.IsTrue(ErrorText.Contains(Format(LineNo, 0, 9) + ': ' + Format(AssetType) + ' ' + UnknownNo + ' '), 'The text names the line, the type and the number: ' + ErrorText);
        Assert.IsTrue(TextField(Response, 'nextStep').Contains(Format(AssetType)), 'The next step names the type.');
    end;

    local procedure AssertCodedFields(Response: JsonObject; UnknownNo: Code[20])
    begin
        Assert.AreEqual('Error', TextField(Response, 'status'), Format(Response));
        Assert.AreEqual('RecordNotFound', TextField(Response, 'code'), Format(Response));
        Assert.AreEqual('productNo', TextField(Response, 'parameter'), Format(Response));
        Assert.AreEqual(UnknownNo, TextField(Response, 'received'), Format(Response));
    end;

    local procedure TextField(Response: JsonObject; ParameterName: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Response.Get(ParameterName, Token), 'The response must include ' + ParameterName);
        exit(Token.AsValue().AsText());
    end;
}
