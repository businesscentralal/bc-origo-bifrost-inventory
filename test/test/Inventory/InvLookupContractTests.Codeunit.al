namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Checks the shipped contract reader for the eleven strict document lookups.</summary>
codeunit 96922 "Inv. Lookup Contract Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>Every document lookup names data and every accepted key in its format error.</summary>
    [Test]
    procedure AllLookupTypes_ErrorsChapter_ListsDataAndKeys()
    var
        Names: List of [Text];
        Name: Text;
        Errors: JsonArray;
        Entry: JsonToken;
        Value: JsonToken;
        TextValue: Text;
        Found: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] All eleven shipping document lookup types.
        PreviousLanguage := GlobalLanguage();
        Names := LookupNames();
        foreach Name in Names do begin
            // [WHEN] Reading their public contract.
            GlobalLanguage(1033);
            Errors := ReadErrors(Name);
            GlobalLanguage(PreviousLanguage);
            Found := 0;
            foreach Entry in Errors do
                if Entry.AsObject().Get('code', Value) then
                    if Value.AsValue().AsText() = 'InvalidParameterFormat' then begin
                        Found += 1;
                        Entry.WriteTo(TextValue);
                        // [THEN] The contract describes data and the exact document key family.
                        Assert.IsTrue(TextValue.Contains('data is not a JSON object'), Name + ': data shape');
                        Assert.IsTrue(TextValue.Contains('documentNo'), Name + ': documentNo');
                        Assert.IsTrue(TextValue.Contains('no, systemId, recordSystemId, id'), Name + ': aliases');
                        if Name.StartsWith('Inventory.TransferOrder.') then
                            Assert.IsTrue(TextValue.Contains('transferOrderNo'), Name + ': transfer alias')
                        else
                            Assert.IsTrue(TextValue.Contains('assemblyOrderNo'), Name + ': assembly alias');
                        Assert.IsFalse(TextValue.Contains('A SystemId or document identifier cannot be read.'), Name + ': obsolete text');
                    end;
            Assert.AreEqual(1, Found, Name + ': one format error');
        end;
    end;

    /// <summary>Aggregation is declared once on every document lookup.</summary>
    [Test]
    procedure AllLookupTypes_ErrorsChapter_ExactlyOneMultipleErrors()
    var
        Names: List of [Text];
        Name: Text;
    begin
        // [GIVEN] Document lookups; [WHEN] read errors; [THEN] exactly one aggregation entry.
        Names := LookupNames();
        foreach Name in Names do
            AssertCodeCount(Name, 'MultipleErrors', 1);
    end;

    /// <summary>Create and Item range lookups retain their distinct non-strict contracts.</summary>
    [Test]
    procedure CreateTypes_DeclareCollectionAndAttributeReadsDoNot()
    begin
        // [GIVEN] Create preflight collects independent errors; attribute reads retain their existing contract.
        AssertCodeCount('Inventory.TransferOrder.Create', 'MultipleErrors', 1);
        AssertCodeCount('Inventory.AssemblyOrder.Create', 'MultipleErrors', 1);
        AssertCodeCount('Inventory.Attribute.Get', 'MultipleErrors', 0);
        AssertCodeCount('Inventory.Attribute.Create', 'MultipleErrors', 0);
        AssertCodeCount('Inventory.Attribute.Update', 'MultipleErrors', 0);
        AssertCodeCount('Inventory.AttributeDefinition.Create', 'MultipleErrors', 1);
    end;

    /// <summary>Blocked attribute refusal translates its sentence while retaining the item and protocol key.</summary>
    [Test]
    procedure AttributeBlocked_BothLanguages_PlaceholderAndKeyPreserved()
    var
        TempItem: Record Item temporary;
        Resolve: Codeunit "Item Attribute Resolve ori";
        PreviousLanguage: Integer;
        English: Text;
        Icelandic: Text;
    begin
        // [GIVEN] A self-contained temporary blocked item; no shared fixture or persistent write.
        TempItem."No." := 'W8-LOCALE';
        TempItem.Blocked := true;
        PreviousLanguage := GlobalLanguage();
        // [WHEN] Native validation refuses the same item in both languages.
        GlobalLanguage(1033);
        asserterror Resolve.AssertItemWritable(TempItem, false);
        English := GetLastErrorText();
        GlobalLanguage(1039);
        asserterror Resolve.AssertItemWritable(TempItem, false);
        Icelandic := GetLastErrorText();
        GlobalLanguage(PreviousLanguage);
        // [THEN] Exact sentences prove translation, interpolation and an unchanged allowBlocked key.
        Assert.AreEqual('Item "W8-LOCALE" is blocked. Pass allowBlocked: true to override.', English, 'English refusal');
        Assert.AreEqual('Varan "W8-LOCALE" er lokuð. Sendu allowBlocked: true til að leyfa breytinguna.', Icelandic, 'Icelandic refusal');
    end;

    /// <summary>Every strict lookup keeps Foundation contract chapters English and restores the caller language.</summary>
    [Test]
    procedure AllLookupTypes_BothLanguages_KeepEnglishContract()
    var
        Names: List of [Text];
        Codes: List of [Text];
        Name: Text;
        Code: Text;
        EnglishErrors: JsonArray;
        IcelandicErrors: JsonArray;
        EnglishEntry: JsonObject;
        IcelandicEntry: JsonObject;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] All eleven document lookup contracts with their five shared error entries.
        Names := LookupNames();
        Codes.Add('MissingParameter');
        Codes.Add('RecordNotFound');
        Codes.Add('ConflictingIdentifiers');
        Codes.Add('InvalidParameterFormat');
        Codes.Add('MultipleErrors');
        PreviousLanguage := GlobalLanguage();
        foreach Name in Names do begin
            // [WHEN] The public contract reader runs under each supported UI language.
            GlobalLanguage(1033);
            EnglishErrors := ReadErrors(Name);
            Assert.AreEqual(1033, GlobalLanguage(), Name + ': preserves English caller language');
            GlobalLanguage(1039);
            IcelandicErrors := ReadErrors(Name);
            Assert.AreEqual(1039, GlobalLanguage(), Name + ': restores Icelandic caller language');
            GlobalLanguage(PreviousLanguage);
            // [THEN] Foundation GetContract intentionally forces English (#777); it restores the caller language.
            foreach Code in Codes do begin
                EnglishEntry := ErrorByCode(EnglishErrors, Code);
                IcelandicEntry := ErrorByCode(IcelandicErrors, Code);
                Assert.AreEqual(EntryText(EnglishEntry, 'when'), EntryText(IcelandicEntry, 'when'), Name + ': stable English explanation ' + Code);
                Assert.AreEqual(EntryText(EnglishEntry, 'fix'), EntryText(IcelandicEntry, 'fix'), Name + ': stable English next step ' + Code);
            end;
            if Name in ['Inventory.TransferOrder.Post', 'Inventory.TransferOrder.PreviewPost'] then begin
                EnglishEntry := ErrorByCode(EnglishErrors, 'MissingParameter');
                Assert.IsTrue(EntryText(EnglishEntry, 'when').Contains('postingType'), Name + ': missing postingType uses the same documented code.');
                Assert.IsTrue(EntryText(EnglishEntry, 'fix').Contains('Ship or Receive'), Name + ': actionable postingType guidance is retained.');
            end;
            IcelandicEntry := ErrorByCode(IcelandicErrors, 'InvalidParameterFormat');
            Assert.IsTrue(EntryText(IcelandicEntry, 'when').Contains('data is not a JSON object'), Name + ': English contract explanation');
            Assert.IsTrue(EntryText(IcelandicEntry, 'when').Contains('no, systemId, recordSystemId, id'), Name + ': invariant identifier keys');
            if Name.StartsWith('Inventory.TransferOrder.') then
                Assert.IsTrue(EntryText(IcelandicEntry, 'when').Contains('documentNo, transferOrderNo'), Name + ': transfer alias')
            else
                Assert.IsTrue(EntryText(IcelandicEntry, 'when').Contains('documentNo, assemblyOrderNo'), Name + ': assembly alias');
            IcelandicEntry := ErrorByCode(IcelandicErrors, 'MultipleErrors');
            Assert.IsTrue(EntryText(IcelandicEntry, 'when').Contains('errors[]'), Name + ': invariant aggregate key');
        end;
    end;

    /// <summary>The six assembly order types list every key the lookup reads, first and in one order, and keep their other parameters (#336).</summary>
    [Test]
    procedure Issue336_AssemblyTypes_ListEveryIdentifierKey()
    begin
        // [GIVEN] The composed contract; [WHEN] parameters is read; [THEN] the exact keys, all optional text, each saying what applies with subject.
        AssertIdentifierKeys('Inventory.AssemblyOrder.Release', AssemblyKeys(), '');
        AssertIdentifierKeys('Inventory.AssemblyOrder.Reopen', AssemblyKeys(), '');
        AssertIdentifierKeys('Inventory.AssemblyOrder.RefreshLines', AssemblyKeys(), '');
        AssertIdentifierKeys('Inventory.AssemblyOrder.Statistics', AssemblyKeys(), '');
        AssertIdentifierKeys('Inventory.AssemblyOrder.Post', AssemblyKeys(), 'postingDate,quantityToAssemble,expectedCount');
        AssertIdentifierKeys('Inventory.AssemblyOrder.PreviewPost', AssemblyKeys(), 'postingDate,quantityToAssemble');
        AssertDescriptionContains('Inventory.AssemblyOrder.Release', 'documentNo', 'MissingParameter');
        AssertDescriptionContains('Inventory.AssemblyOrder.Release', 'documentNo', 'ConflictingIdentifiers');
    end;

    /// <summary>The five transfer order types list every key the lookup reads, first and in one order, and keep postingType (#372).</summary>
    [Test]
    procedure Issue372_TransferTypes_ListEveryIdentifierKey()
    var
        TypeName: Text;
    begin
        // [GIVEN] The composed contract; [WHEN] parameters is read; [THEN] the exact keys, all optional text, each saying what applies with subject.
        AssertIdentifierKeys('Inventory.TransferOrder.Release', TransferKeys(), '');
        AssertIdentifierKeys('Inventory.TransferOrder.Reopen', TransferKeys(), '');
        AssertIdentifierKeys('Inventory.TransferOrder.Statistics', TransferKeys(), '');
        AssertIdentifierKeys('Inventory.TransferOrder.Post', TransferKeys(), 'postingType,expectedCount');
        AssertIdentifierKeys('Inventory.TransferOrder.PreviewPost', TransferKeys(), 'postingType');
        foreach TypeName in 'Release,Reopen,Statistics,Post,PreviewPost'.Split(',') do begin
            TypeName := 'Inventory.TransferOrder.' + TypeName;
            AssertDescriptionContains(TypeName, 'documentNo', 'The transfer order number.');
            AssertDescriptionContains(TypeName, 'documentNo', 'MissingParameter');
            AssertDescriptionContains(TypeName, 'documentNo', 'RecordNotFound');
            AssertDescriptionContains(TypeName, 'documentNo', 'ConflictingIdentifiers');
            AssertDescriptionContains(TypeName, 'systemId', 'InvalidParameterFormat');
            AssertDescriptionContains(TypeName, 'transferOrderNo', 'Alias of documentNo');
            AssertDescriptionContains(TypeName, 'no', 'Alias of documentNo');
            AssertDescriptionContains(TypeName, 'recordSystemId', 'Alias of systemId');
            AssertDescriptionContains(TypeName, 'id', 'Alias of systemId');
        end;
    end;

    /// <summary>The three item attribute types list every key the item lookup reads, in the order it reads them (#336).</summary>
    [Test]
    procedure Issue336_AttributeTypes_ListEveryIdentifierKey()
    begin
        AssertIdentifierKeys('Inventory.Attribute.Get', ItemKeys(), 'includeUnassigned,attributeNames,attributeIds');
        AssertIdentifierKeys('Inventory.Attribute.Create', ItemKeys(), 'attributes,allowBlocked');
        AssertIdentifierKeys('Inventory.Attribute.Update', ItemKeys(), 'attributes,allowBlocked');
        // Without a selection Get reads every item that is not blocked; Create and Update are refused (#335).
        AssertDescriptionContains('Inventory.Attribute.Get', 'itemNo', 'every item that is not blocked');
        AssertDescriptionContains('Inventory.Attribute.Create', 'itemNo', 'MissingParameter');
        AssertDescriptionContains('Inventory.Attribute.Update', 'itemNo', 'MissingParameter');
        AssertDescriptionContains('Inventory.Attribute.Get', 'tableView', 'Every item it selects');
        AssertDescriptionContains('Inventory.Attribute.Create', 'tableView', 'the first item it selects');
        AssertDescriptionContains('Inventory.Attribute.Update', 'tableView', 'the first item it selects');
    end;

    /// <summary>AssemblyOrder.Create has no existing order to name: subject is not used and no target is listed (#336).</summary>
    [Test]
    procedure Issue336_AssemblyCreate_SubjectIsNotUsed()
    begin
        AssertSubjectNotUsed('Inventory.AssemblyOrder.Create', 'The assembly order is created from data; subject is not used.');
    end;

    /// <summary>TransferOrder.Create has no existing order to name: subject is not used and no target is listed (#372).</summary>
    [Test]
    procedure Issue372_TransferCreate_SubjectIsNotUsed()
    begin
        AssertSubjectNotUsed('Inventory.TransferOrder.Create', 'The transfer order is created from data; subject is not used.');
    end;

    local procedure AssertSubjectNotUsed(TypeName: Text; ExpectedDescription: Text)
    var
        Contract: JsonObject;
        Subject: JsonObject;
        Token: JsonToken;
    begin
        ReadContract(TypeName, Contract);
        Contract.Get('envelope', Token);
        Token.AsObject().Get('subject', Token);
        Subject := Token.AsObject();
        Assert.AreEqual('notUsed', EntryText(Subject, 'use'), 'subject use');
        Assert.AreEqual(ExpectedDescription, EntryText(Subject, 'description'), 'subject description');
        Subject.Get('forms', Token);
        Assert.AreEqual(0, Token.AsArray().Count(), 'subject forms');
        Assert.IsFalse(Contract.Contains('target'), 'No existing order is a target.');
    end;

    local procedure AssertIdentifierKeys(TypeName: Text; IdentifierKeys: Text; OtherKeys: Text)
    var
        Contract: JsonObject;
        Entry: JsonToken;
        Token: JsonToken;
        Actual: Text;
        Expected: Text;
        KeyName: Text;
    begin
        ReadContract(TypeName, Contract);
        Assert.IsTrue(Contract.Get('parameters', Token), TypeName + ' has a parameters chapter.');
        foreach Entry in Token.AsArray() do begin
            KeyName := EntryText(Entry.AsObject(), 'name');
            Actual += ',' + KeyName;
            if IdentifierKeys.Split(',').Contains(KeyName) then begin
                Assert.AreEqual('string', EntryText(Entry.AsObject(), 'type'), TypeName + ' type of ' + KeyName);
                Assert.AreEqual('false', LowerCase(EntryText(Entry.AsObject(), 'required')), TypeName + ' required of ' + KeyName);
                Assert.IsTrue(EntryText(Entry.AsObject(), 'description').Contains('subject'), TypeName + ' says what applies with subject for ' + KeyName);
            end;
        end;
        Expected := ',' + IdentifierKeys;
        if OtherKeys <> '' then
            Expected += ',' + OtherKeys;
        Assert.AreEqual(Expected, Actual, TypeName + ' parameters, exact list and order.');
    end;

    local procedure AssertDescriptionContains(TypeName: Text; KeyName: Text; Expected: Text)
    var
        Contract: JsonObject;
        Entry: JsonToken;
        Token: JsonToken;
    begin
        ReadContract(TypeName, Contract);
        Contract.Get('parameters', Token);
        foreach Entry in Token.AsArray() do
            if EntryText(Entry.AsObject(), 'name') = KeyName then begin
                Assert.IsTrue(EntryText(Entry.AsObject(), 'description').Contains(Expected), TypeName + ' ' + KeyName + ': ' + Expected);
                exit;
            end;
        Assert.Fail(TypeName + ' does not list ' + KeyName);
    end;

    local procedure ReadContract(TypeName: Text; var Contract: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
    begin
        MessageType := Enum::"Message Type ori".FromInteger(MessageType.Ordinals().Get(MessageType.Names().IndexOf(TypeName)));
        Clear(Contract);
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), TypeName + ' has a contract.');
    end;

    local procedure AssemblyKeys(): Text
    begin
        exit('documentNo,systemId,assemblyOrderNo,no,recordSystemId,id');
    end;

    local procedure TransferKeys(): Text
    begin
        exit('documentNo,systemId,transferOrderNo,no,recordSystemId,id');
    end;

    local procedure ItemKeys(): Text
    begin
        exit('itemNo,itemId,id,systemId,recordSystemId,tableView');
    end;

    local procedure ErrorByCode(Errors: JsonArray; Code: Text) Result: JsonObject
    var
        Entry: JsonToken;
        Value: JsonToken;
        Count: Integer;
    begin
        foreach Entry in Errors do
            if Entry.AsObject().Get('code', Value) then
                if Value.AsValue().AsText() = Code then begin
                    // The shared entry includes postingType; count it too so duplicate codes still fail.
                    Result := Entry.AsObject();
                    Count += 1;
                end;
        Assert.AreEqual(1, Count, 'Exactly one stable ' + Code + ' entry in each language.');
    end;

    local procedure EntryText(Entry: JsonObject; FieldName: Text): Text
    var
        Value: JsonToken;
    begin
        Assert.IsTrue(Entry.Get(FieldName, Value), 'Required help entry field ' + FieldName);
        Assert.IsTrue(Value.AsValue().AsText() <> '', 'Nonempty help text ' + FieldName);
        exit(Value.AsValue().AsText());
    end;

    local procedure ReadErrors(Name: Text) Errors: JsonArray
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Contract: JsonObject;
        Token: JsonToken;
    begin
        Names := MessageType.Names();
        Assert.IsTrue(Names.Contains(Name), 'Registered type ' + Name);
        MessageType := "Message Type ori".FromInteger(MessageType.Ordinals().Get(Names.IndexOf(Name)));
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Contract for ' + Name);
        Assert.IsTrue(Contract.Get('errors', Token), 'Errors chapter for ' + Name);
        Errors := Token.AsArray();
    end;

    local procedure AssertCodeCount(Name: Text; Code: Text; Expected: Integer)
    var
        Errors: JsonArray;
        Entry: JsonToken;
        Value: JsonToken;
        Count: Integer;
    begin
        Errors := ReadErrors(Name);
        foreach Entry in Errors do
            if Entry.AsObject().Get('code', Value) then
                if Value.AsValue().AsText() = Code then
                    Count += 1;
        Assert.AreEqual(Expected, Count, Name + ': ' + Code);
    end;

    local procedure LookupNames() Names: List of [Text]
    begin
        Names.Add('Inventory.TransferOrder.Release');
        Names.Add('Inventory.TransferOrder.Reopen');
        Names.Add('Inventory.TransferOrder.Post');
        Names.Add('Inventory.TransferOrder.PreviewPost');
        Names.Add('Inventory.TransferOrder.Statistics');
        Names.Add('Inventory.AssemblyOrder.RefreshLines');
        Names.Add('Inventory.AssemblyOrder.Release');
        Names.Add('Inventory.AssemblyOrder.Reopen');
        Names.Add('Inventory.AssemblyOrder.Post');
        Names.Add('Inventory.AssemblyOrder.PreviewPost');
        Names.Add('Inventory.AssemblyOrder.Statistics');
    end;
}
