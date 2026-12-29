namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Item.Attribute.Get / Create / Update and AC-9 write restriction.
/// </summary>
codeunit 96900 "Item Attribute Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Library: Codeunit "Inventory Test Library ori";
        SessionLanguageId: Integer;

    [Test]
    procedure Get_ByItemNo_ReturnsAttributes()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        ItemsToken: JsonToken;
        ItemsArray: JsonArray;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);
        Mapping.Init();
        Mapping."Table ID" := Database::Item;
        Mapping."No." := Item."No.";
        Mapping."Item Attribute ID" := ItemAttribute.ID;
        Mapping.Validate("Item Attribute Value ID", ValueA.ID);
        Mapping.Insert(true);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Get", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');
        Assert.IsTrue(ResponseJson.Get('items', ItemsToken), 'items missing');
        ItemsArray := ItemsToken.AsArray();
        Assert.IsTrue(ItemsArray.Count() > 0, 'expected at least one item');
    end;

    [Test]
    procedure Get_EmptyFilter_ReturnsRecordNotFound_1033()
    var
        Item: Record Item;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        OldLanguage: Integer;
    begin
        InitializeLanguage();
        Item.SetRange("No.", 'ZZW8148-NO-ITEM');
        Assert.IsTrue(Item.IsEmpty(), 'The selected fixture range is empty.');
        Request.Add('tableView', EnglishView(Item));
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", '', Request, false);
        GlobalLanguage(OldLanguage);
        Library.AssertStatus(Response, 'Error');
        Assert.IsTrue(Response.Get('code', Token), 'The Foundation range resolver supplies a code.');
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'The empty range uses the declared Foundation lookup refusal.');
    end;

    [Test]
    procedure Get_EmptyFilter_ReturnsRecordNotFound_1039()
    var
        Item: Record Item;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        OldLanguage: Integer;
    begin
        InitializeLanguage();
        Item.SetRange("No.", 'ZZW8148-NO-ITEM');
        Assert.IsTrue(Item.IsEmpty(), 'The selected fixture range is empty.');
        Request.Add('tableView', EnglishView(Item));
        OldLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Response := Library.ExecuteType("Message Type ori"::"Inventory.Attribute.Get", '', Request, false);
        GlobalLanguage(OldLanguage);
        Library.AssertStatus(Response, 'Error');
        Assert.IsTrue(Response.Get('code', Token), 'The Foundation range resolver supplies a code.');
        Assert.AreEqual('RecordNotFound', Token.AsValue().AsText(), 'The empty range uses the declared Foundation lookup refusal.');
    end;

    [Test]
    procedure Get_MissingItem_ReturnsError()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Get", 'NO-SUCH-ITEM-ZZZ', RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Error');
    end;

    [Test]
    procedure Create_Idempotent_SameValue_ChangedFalse()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        ResultsToken: JsonToken;
        ResultsArray: JsonArray;
        ResultObj: JsonObject;
        ChangedToken: JsonToken;
        ResultToken: JsonToken;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('type', 'Option');
        AttrObj.Add('value', 'Blue');
        AttrObj.Add('createValueIfMissing', true);
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Create", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Create", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');
        Assert.IsTrue(ResponseJson.Get('results', ResultsToken), 'results missing');
        ResultsArray := ResultsToken.AsArray();
        ResultsArray.Get(0, ResultToken);
        ResultObj := ResultToken.AsObject();
        Assert.IsTrue(ResultObj.Get('changed', ChangedToken), 'changed missing');
        Assert.IsFalse(ChangedToken.AsValue().AsBoolean(), 'second call should be changed:false');
    end;

    [Test]
    procedure Create_ConflictWithoutOverwrite_ReturnsError()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);
        Mapping.Init();
        Mapping."Table ID" := Database::Item;
        Mapping."No." := Item."No.";
        Mapping."Item Attribute ID" := ItemAttribute.ID;
        Mapping.Validate("Item Attribute Value ID", ValueA.ID);
        Mapping.Insert(true);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('value', 'Red');
        AttrObj.Add('overwrite', false);
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Create", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Error');
    end;

    [Test]
    procedure Create_ConflictWithOverwrite_Succeeds()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);
        Mapping.Init();
        Mapping."Table ID" := Database::Item;
        Mapping."No." := Item."No.";
        Mapping."Item Attribute ID" := ItemAttribute.ID;
        Mapping.Validate("Item Attribute Value ID", ValueA.ID);
        Mapping.Insert(true);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('value', 'Red');
        AttrObj.Add('overwrite', true);
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Create", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');
    end;

    [Test]
    procedure Update_Existing_ReturnsBeforeAfter()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        ResultsToken: JsonToken;
        ResultsArray: JsonArray;
        ResultToken: JsonToken;
        ResultObj: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);
        Mapping.Init();
        Mapping."Table ID" := Database::Item;
        Mapping."No." := Item."No.";
        Mapping."Item Attribute ID" := ItemAttribute.ID;
        Mapping.Validate("Item Attribute Value ID", ValueA.ID);
        Mapping.Insert(true);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('value', 'Red');
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Update", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');
        Assert.IsTrue(ResponseJson.Get('results', ResultsToken), 'results missing');
        ResultsArray := ResultsToken.AsArray();
        ResultsArray.Get(0, ResultToken);
        ResultObj := ResultToken.AsObject();
        Assert.IsTrue(ResultObj.Contains('before'), 'before missing');
        Assert.IsTrue(ResultObj.Contains('after'), 'after missing');
    end;

    [Test]
    procedure Update_MissingMapping_ReturnsError()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureInventoryItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('value', 'Red');
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Update", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Error');
    end;

    [Test]
    procedure Create_ServiceItem_Accepted()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        ValueA: Record "Item Attribute Value";
        ValueB: Record "Item Attribute Value";
        RequestJson: JsonObject;
        AttrArray: JsonArray;
        AttrObj: JsonObject;
        ResponseJson: JsonObject;
        MessageType: Enum "Message Type ori";
    begin
        InitializeLanguage();
        Library.Initialize();
        Library.EnsureServiceItem(Item);
        Library.CreateOptionAttribute('Color', ItemAttribute, ValueA, ValueB);

        AttrObj.Add('name', ItemAttribute.Name);
        AttrObj.Add('value', 'Blue');
        AttrObj.Add('createValueIfMissing', true);
        AttrArray.Add(AttrObj);
        RequestJson.Add('attributes', AttrArray);

        ResponseJson := Library.ExecuteType(MessageType::"Inventory.Attribute.Create", Item."No.", RequestJson, false);
        Library.AssertStatus(ResponseJson, 'Success');
    end;

    [Test]
    procedure Enum_ValuesResolveToImpl()
    var
        MessageType: Enum "Message Type ori";
        MsgInterface: Interface "Msg Interface ori";
    begin
        InitializeLanguage();
        MessageType := MessageType::"Inventory.Attribute.Get";
        MsgInterface := MessageType;
        Assert.AreNotEqual('', MsgInterface.GetDescription(), 'Get description');

        MessageType := MessageType::"Inventory.Attribute.Create";
        MsgInterface := MessageType;
        Assert.AreNotEqual('', MsgInterface.GetDescription(), 'Create description');

        MessageType := MessageType::"Inventory.Attribute.Update";
        MsgInterface := MessageType;
        Assert.AreNotEqual('', MsgInterface.GetDescription(), 'Update description');

        MessageType := MessageType::"Inventory.AttributeDefinition.Create";
        MsgInterface := MessageType;
        Assert.AreNotEqual('', MsgInterface.GetDescription(), 'Definition description');
    end;

    [Test]
    procedure DataRecords_WriteRestricted_AttributeTables()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        InitializeLanguage();
        Library.Initialize();
        TempArgument.Init();
        TempArgument.Insert(true);
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Item Attribute", false), '7500');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Item Attribute Value", false), '7501');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Item Attr. Value Translation", false), '7504');
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Item Attribute Value Mapping", false), '7505');
        Assert.IsFalse(TempArgument.IsTableWriteRestrictedForDataRecords(Database::Item, false), 'Item 27 must not be restricted');
    end;
    /// <summary>Invalid attribute arrays return the coded issue148 refusal declared by help.</summary>
    [Test]
    procedure Create_InvalidAttributes_MatchesHelpCode()
    begin
        InitializeLanguage();
        AssertInvalidAttributes("Message Type ori"::"Inventory.Attribute.Create");
    end;

    /// <summary>Update documents InvalidLine for missing, empty and non-array attributes.</summary>
    [Test]
    procedure Update_InvalidAttributes_MatchesHelpCode()
    begin
        InitializeLanguage();
        AssertInvalidAttributes("Message Type ori"::"Inventory.Attribute.Update");
    end;

    local procedure AssertInvalidAttributes(MessageType: Enum "Message Type ori")
    var
        Item: Record Item;
        InventorySetup: Record "Inventory Setup ori";
        Helper: Codeunit "Assembly Order Test Helper";
        Contract: Interface "Msg Contract ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Attributes: JsonArray;
        Errors: JsonArray;
        Entry: JsonToken;
        Token: JsonToken;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Scenario: Integer;
        Found: Boolean;
        AttributesEnabled: Boolean;
    begin
        Library.Initialize();
        InventorySetup.InsertIfNotExists();
        AttributesEnabled := InventorySetup.Attributes;
        InventorySetup.Attributes := true;
        InventorySetup.Modify(true);
        Item.Init();
        Item."No." := CopyStr('ZZ152' + DelChr(Format(CreateGuid()), '=', '{}-'), 1, MaxStrLen(Item."No."));
        Item.Description := 'Inventory attribute refusal test';
        Item.Insert(true);
        // Story148 AC01 supersedes the older help-only175 BusinessCentralError expectation.
        Contract := MessageType;
        Contract.GetErrors(Errors);
        foreach Entry in Errors do
            if Entry.AsObject().Get('when', Token) then
                if Token.AsValue().AsText() = 'attributes is absent, empty, not an array, or contains an entry that is not an object.' then begin
                    Found := true;
                    Assert.IsTrue(Entry.AsObject().Get('code', Token), 'Invalid array help needs a code.');
                    Assert.AreEqual('InvalidLine', Token.AsValue().AsText(), 'Issue148 help declares the coded validation refusal.');
                end;
        Assert.IsTrue(Found, 'Help must describe invalid attribute arrays.');
        PreviousLanguage := GlobalLanguage();
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                GlobalLanguage(LanguageId);
                for Scenario := 1 to 3 do begin
                    Clear(RequestJson);
                    case Scenario of
                        2:
                            RequestJson.Add('attributes', Attributes);
                        3:
                            RequestJson.Add('attributes', 'not an array');
                    end;
                    Clear(ResponseJson);
                    // EnqueueAndProcess preserves the requested language; Execute uses the company default.
                    Helper.ProcessMessage(MessageType, Item."No.", RequestJson, ResponseJson);
                    Library.AssertStatus(ResponseJson, 'Error');
                    Assert.IsTrue(ResponseJson.Get('code', Token), 'Runtime error needs a code.');
                    Assert.AreEqual('InvalidLine', Token.AsValue().AsText(), 'Invalid array runtime code matches help.');
                    Assert.IsTrue(ResponseJson.Get('parameter', Token), 'Invalid array refusal names the parameter.');
                    Assert.AreEqual('attributes', Token.AsValue().AsText(), 'Invalid array parameter.');
                    Assert.IsTrue(ResponseJson.Get('expected', Token), 'Invalid array refusal states the expected shape.');
                    if LanguageId = 1033 then
                        Assert.AreEqual('a non-empty array of attribute objects', Token.AsValue().AsText(), 'English expected shape.')
                    else
                        Assert.AreEqual('fylki eigindahluta sem er ekki tómt', Token.AsValue().AsText(), 'Icelandic expected shape.');
                    Assert.IsTrue(ResponseJson.Get('nextStep', Token), 'Invalid array refusal has a next step.');
                    if LanguageId = 1033 then
                        Assert.AreEqual('Send at least one attribute object in data.attributes.', Token.AsValue().AsText(), 'English next step.')
                    else
                        Assert.AreEqual('Sendu a.m.k. einn eigindahlut í data.attributes.', Token.AsValue().AsText(), 'Icelandic next step.');
                    Assert.IsTrue(ResponseJson.Get('error', Token), 'Runtime error needs text.');
                    if LanguageId = 1033 then
                        Assert.AreEqual('Request data.attributes must be a non-empty array.', Token.AsValue().AsText(), 'English refusal.')
                    else
                        Assert.AreEqual('data.attributes í beiðninni verður að vera fylki sem er ekki tómt.', Token.AsValue().AsText(), 'Icelandic refusal.');
                end;
            end;
        GlobalLanguage(PreviousLanguage);
        Item.Delete(true);
        InventorySetup.Get();
        InventorySetup.Attributes := AttributesEnabled;
        InventorySetup.Modify(true);
    end;

    /// <summary>Issue 341: English callers get ISO dates from Create, Update and Get.</summary>
    [Test]
    procedure Issue341_DateValuesAreIso_1033()
    begin
        InitializeLanguage();
        AssertDateValuesAreIso(1033);
    end;

    /// <summary>Issue 341: Icelandic callers get the same ISO dates.</summary>
    [Test]
    procedure Issue341_DateValuesAreIso_1039()
    begin
        InitializeLanguage();
        AssertDateValuesAreIso(1039);
    end;

    /// <summary>Issue 341: a date attribute without a date keeps its empty text in English and Icelandic.</summary>
    [Test]
    procedure Issue341_EmptyDatesStayEmpty()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        BlankValue: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
        Response: JsonObject;
        Result: JsonObject;
        LanguageId: Integer;
        WasEnabled: Boolean;
    begin
        InitializeLanguage();
        WasEnabled := SetAttributesDomain(true);
        foreach LanguageId in TestLanguages() do begin
            CreateOwnedFixture(ItemAttribute.Type::Date, Item, ItemAttribute);

            Result := GetAttribute(Item, ItemAttribute, LanguageId);
            AssertProperty(Result, 'value', '');
            AssertProperty(Result, 'dateValue', '');
            AssertProperty(Result, 'valueId', '0');

            BlankValue.Init();
            BlankValue."Attribute ID" := ItemAttribute.ID;
            BlankValue.ID := 0;
            BlankValue.Insert(true);
            Mapping.Init();
            Mapping."Table ID" := Database::Item;
            Mapping."No." := Item."No.";
            Mapping."Item Attribute ID" := ItemAttribute.ID;
            Mapping."Item Attribute Value ID" := BlankValue.ID;
            Mapping.Insert(true);

            Result := GetAttribute(Item, ItemAttribute, LanguageId);
            AssertProperty(Result, 'value', '');
            AssertProperty(Result, 'dateValue', '');
            AssertProperty(Result, 'valueId', Format(BlankValue.ID, 0, 9));

            Response := SendAttribute("Message Type ori"::"Inventory.Attribute.Update", Item, ItemAttribute, 'dateValue', '2026-03-04', false, LanguageId);
            Result := FirstResult(Response);
            AssertProperty(Result, 'before', '');
            AssertProperty(Result, 'after', '2026-03-04');

            DeleteOwnedFixture(Item, ItemAttribute);
        end;
        SetAttributesDomain(WasEnabled);
    end;

    /// <summary>Issue 341: text, option and number attributes still answer with the stored value text, also when it looks like a date.</summary>
    [Test]
    procedure Issue341_OtherTypesKeepStoredText()
    var
        ItemAttribute: Record "Item Attribute";
        WasEnabled: Boolean;
    begin
        InitializeLanguage();
        WasEnabled := SetAttributesDomain(true);
        AssertStoredTextIsReturned(ItemAttribute.Type::Text, 'value', '03/04/26', '04/03/26');
        AssertStoredTextIsReturned(ItemAttribute.Type::Option, 'value', 'Blue', 'Red');
        AssertStoredTextIsReturned(ItemAttribute.Type::Decimal, 'numericValue', '1234.5', '2.25');
        AssertStoredTextIsReturned(ItemAttribute.Type::Integer, 'numericValue', '1234', '2');
        SetAttributesDomain(WasEnabled);
    end;

    /// <summary>Issue 341: a caller with Bifrost Full Access and the native business user permissions, not SUPER, gets ISO dates.</summary>
    [Test]
    procedure Issue341_RestrictedCaller_GetsIsoDates()
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        CreateResponse: JsonObject;
        UpdateResponse: JsonObject;
        Result: JsonObject;
        WasEnabled: Boolean;
    begin
        InitializeLanguage();
        WasEnabled := SetAttributesDomain(true);
        CreateOwnedFixture(ItemAttribute.Type::Date, Item, ItemAttribute);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        CreateResponse := SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, 'dateValue', '2026-03-04', false, 1033);
        UpdateResponse := SendAttribute("Message Type ori"::"Inventory.Attribute.Update", Item, ItemAttribute, 'dateValue', '2026-04-03', false, 1033);
        Result := GetAttribute(Item, ItemAttribute, 1033);
        LowerPermissions.SetOutsideO365Scope();

        AssertProperty(FirstResult(CreateResponse), 'value', '2026-03-04');
        AssertProperty(FirstResult(UpdateResponse), 'before', '2026-03-04');
        AssertProperty(FirstResult(UpdateResponse), 'after', '2026-04-03');
        AssertProperty(Result, 'value', '2026-04-03');
        DeleteOwnedFixture(Item, ItemAttribute);
        SetAttributesDomain(WasEnabled);
    end;

    local procedure AssertDateValuesAreIso(LanguageId: Integer)
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        StoredValue: Record "Item Attribute Value";
        Response: JsonObject;
        Result: JsonObject;
        PreviousLanguage: Integer;
        StoredText: Text;
        WasEnabled: Boolean;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        WasEnabled := SetAttributesDomain(true);
        CreateOwnedFixture(ItemAttribute.Type::Date, Item, ItemAttribute);

        // First assignment
        Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, 'dateValue', '2026-03-04', false, LanguageId));
        AssertProperty(Result, 'value', '2026-03-04');
        AssertProperty(Result, 'changed', 'true');
        Assert.IsFalse(Result.Contains('before'), 'A first assignment has no before.');
        Assert.IsFalse(Result.Contains('dateValue'), 'Create returns no dateValue.');
        FindMappedValue(Item, ItemAttribute, StoredValue);
        Assert.AreEqual(DMY2Date(4, 3, 2026), StoredValue."Date Value", 'Stored date.');
        StoredText := StoredValue.Value;

        // The same date again, sent as text
        Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, 'value', '2026-03-04', false, LanguageId));
        AssertProperty(Result, 'value', '2026-03-04');
        AssertProperty(Result, 'changed', 'false');
        Assert.IsFalse(Result.Contains('before'), 'An equal value has no before.');

        // Another date without overwrite is refused and changes nothing
        Response := SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, 'dateValue', '2026-04-03', false, LanguageId);
        Library.AssertStatus(Response, 'Error');
        FindMappedValue(Item, ItemAttribute, StoredValue);
        Assert.AreEqual(DMY2Date(4, 3, 2026), StoredValue."Date Value", 'The refused call keeps the date.');

        // Overwrite
        Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, 'dateValue', '2026-04-03', true, LanguageId));
        AssertProperty(Result, 'before', '2026-03-04');
        AssertProperty(Result, 'value', '2026-04-03');
        AssertProperty(Result, 'changed', 'true');

        // Update
        Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Update", Item, ItemAttribute, 'dateValue', '2026-03-04', false, LanguageId));
        AssertProperty(Result, 'before', '2026-04-03');
        AssertProperty(Result, 'after', '2026-03-04');
        Assert.IsFalse(Result.Contains('changed'), 'Update returns no changed.');
        Assert.IsFalse(Result.Contains('value'), 'Update returns no value.');

        // Update to the same date
        Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Update", Item, ItemAttribute, 'dateValue', '2026-03-04', false, LanguageId));
        AssertProperty(Result, 'before', '2026-03-04');
        AssertProperty(Result, 'after', '2026-03-04');

        // Get
        Result := GetAttribute(Item, ItemAttribute, LanguageId);
        AssertProperty(Result, 'value', '2026-03-04');
        AssertProperty(Result, 'dateValue', '2026-03-04');

        FindMappedValue(Item, ItemAttribute, StoredValue);
        Assert.AreEqual(StoredText, StoredValue.Value, 'The stored text is not changed.');
        DeleteOwnedFixture(Item, ItemAttribute);
        SetAttributesDomain(WasEnabled);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertStoredTextIsReturned(AttributeType: Option; KeyName: Text; FirstValue: Text; SecondValue: Text)
    var
        Item: Record Item;
        ItemAttribute: Record "Item Attribute";
        StoredValue: Record "Item Attribute Value";
        Result: JsonObject;
        FirstText: Text;
        LanguageId: Integer;
    begin
        foreach LanguageId in TestLanguages() do begin
            CreateOwnedFixture(AttributeType, Item, ItemAttribute);
            Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Create", Item, ItemAttribute, KeyName, FirstValue, false, LanguageId));
            FindMappedValue(Item, ItemAttribute, StoredValue);
            FirstText := StoredValue.Value;
            Assert.AreNotEqual('', FirstText, 'The first value is stored.');
            AssertProperty(Result, 'value', FirstText);

            Result := FirstResult(SendAttribute("Message Type ori"::"Inventory.Attribute.Update", Item, ItemAttribute, KeyName, SecondValue, false, LanguageId));
            FindMappedValue(Item, ItemAttribute, StoredValue);
            Assert.AreNotEqual(FirstText, StoredValue.Value, 'The second value is stored.');
            AssertProperty(Result, 'before', FirstText);
            AssertProperty(Result, 'after', StoredValue.Value);

            Result := GetAttribute(Item, ItemAttribute, LanguageId);
            AssertProperty(Result, 'value', StoredValue.Value);
            AssertProperty(Result, 'dateValue', '');
            DeleteOwnedFixture(Item, ItemAttribute);
        end;
    end;

    local procedure TestLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure SetAttributesDomain(Enabled: Boolean) WasEnabled: Boolean
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        InventorySetup.InsertIfNotExists();
        InventorySetup.Get();
        WasEnabled := InventorySetup.Attributes;
        InventorySetup.Attributes := Enabled;
        InventorySetup.Modify(true);
    end;

    local procedure CreateOwnedFixture(AttributeType: Option; var Item: Record Item; var ItemAttribute: Record "Item Attribute")
    begin
        Clear(Item);
        Item."No." := CopyStr('ZZ341' + DelChr(Format(CreateGuid()), '=', '{}-'), 1, MaxStrLen(Item."No."));
        Item.Description := 'Inventory attribute date test';
        Item.Insert(true);
        Clear(ItemAttribute);
        ItemAttribute.Validate(Name, CopyStr('ZZ341 ' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(ItemAttribute.Name)));
        ItemAttribute.Validate(Type, AttributeType);
        ItemAttribute.Insert(true);
    end;

    local procedure DeleteOwnedFixture(Item: Record Item; ItemAttribute: Record "Item Attribute")
    var
        ItemAttributeValue: Record "Item Attribute Value";
        Mapping: Record "Item Attribute Value Mapping";
    begin
        Mapping.SetRange("Item Attribute ID", ItemAttribute.ID);
        Mapping.DeleteAll(true);
        ItemAttributeValue.SetRange("Attribute ID", ItemAttribute.ID);
        ItemAttributeValue.DeleteAll(true);
        ItemAttribute.Get(ItemAttribute.ID);
        ItemAttribute.Delete(true);
        Item.Get(Item."No.");
        Item.Delete(true);
    end;

    local procedure FindMappedValue(Item: Record Item; ItemAttribute: Record "Item Attribute"; var ItemAttributeValue: Record "Item Attribute Value")
    var
        Mapping: Record "Item Attribute Value Mapping";
    begin
        Mapping.Get(Database::Item, Item."No.", ItemAttribute.ID);
        ItemAttributeValue.Get(ItemAttribute.ID, Mapping."Item Attribute Value ID");
    end;

    local procedure SendAttribute(MessageType: Enum "Message Type ori"; Item: Record Item; ItemAttribute: Record "Item Attribute"; KeyName: Text; ValueText: Text; Overwrite: Boolean; LanguageId: Integer) Response: JsonObject
    var
        Helper: Codeunit "Transfer Order Test Helper";
        NumericValue: Decimal;
        Request: JsonObject;
        Attribute: JsonObject;
        Attributes: JsonArray;
    begin
        Attribute.Add('name', ItemAttribute.Name);
        if KeyName = 'numericValue' then begin
            Evaluate(NumericValue, ValueText, 9);
            Attribute.Add(KeyName, NumericValue);
        end else
            Attribute.Add(KeyName, ValueText);
        if MessageType = MessageType::"Inventory.Attribute.Create" then begin
            Attribute.Add('overwrite', Overwrite);
            Attribute.Add('createValueIfMissing', true);
        end else
            if ItemAttribute.Type = ItemAttribute.Type::Option then
                Attribute.Add('createValueIfMissing', true);
        Attributes.Add(Attribute);
        Request.Add('attributes', Attributes);
        Helper.ProcessMessage(MessageType, Item."No.", Request, LanguageId, Response);
    end;

    local procedure GetAttribute(Item: Record Item; ItemAttribute: Record "Item Attribute"; LanguageId: Integer): JsonObject
    var
        Helper: Codeunit "Transfer Order Test Helper";
        Request: JsonObject;
        Response: JsonObject;
        AttributeIds: JsonArray;
        Token: JsonToken;
    begin
        AttributeIds.Add(ItemAttribute.ID);
        Request.Add('attributeIds', AttributeIds);
        Request.Add('includeUnassigned', true);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Attribute.Get", Item."No.", Request, LanguageId, Response);
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.SelectToken('items[0].attributes', Token), 'attributes missing');
        Assert.AreEqual(1, Token.AsArray().Count(), 'One attribute passes the filter.');
        Token.AsArray().Get(0, Token);
        exit(Token.AsObject());
    end;

    local procedure FirstResult(Response: JsonObject): JsonObject
    var
        Token: JsonToken;
    begin
        Library.AssertStatus(Response, 'Success');
        Assert.IsTrue(Response.SelectToken('results[0]', Token), 'results missing');
        exit(Token.AsObject());
    end;

    local procedure AssertProperty(Result: JsonObject; PropertyName: Text; Expected: Text)
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Result.Get(PropertyName, Token), 'Response property missing: ' + PropertyName);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), 'Response property ' + PropertyName);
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

    local procedure InitializeLanguage()
    begin
        // A failed test skips its own restore, so every test starts in the language of the test session.
        if SessionLanguageId = 0 then
            SessionLanguageId := GlobalLanguage();
        GlobalLanguage(SessionLanguageId);
    end;
}
