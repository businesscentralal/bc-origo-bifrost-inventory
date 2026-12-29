namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Reflection;
using System.TestLibraries.Utilities;

/// <summary>
/// Completeness guard for the contract and discovery of every Inventory message type, as Foundation does for its own
/// types: every chapter is declared, every error carries a machine code, the direction matches the effect and the
/// discovery texts exist in English and Icelandic. A type added later fails here until it is complete.
/// </summary>
codeunit 96970 "Inv. Contract Parity Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        DomainListingGuidanceTok: Label 'The domain switch in Inventory Setup only decides whether the type is listed; a call is not refused because of it.', Locked = true;

    /// <summary>Every Inventory type declares the envelope, target, response, errors, effect, related, overview, notes and examples chapters.</summary>
    [Test]
    procedure EveryType_DeclaresEveryRequiredChapter()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        TypeName: Text;
        TypeCount: Integer;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), TypeName + ' has a contract.');
            Assert.IsTrue(Contract.Contains('envelope'), TypeName + ' declares the envelope.');
            if PinnedNoTargetTypes().Contains(TypeName) then
                Assert.IsFalse(Contract.Contains('target'), TypeName + ' addresses no record and an existing test pins its target as absent.')
            else
                Assert.IsTrue(Contract.Contains('target'), TypeName + ' declares the target.');
            Assert.IsTrue(Contract.Contains('response'), TypeName + ' declares the response.');
            Assert.IsTrue(Contract.Contains('errors'), TypeName + ' declares the errors.');
            Assert.IsTrue(Contract.Contains('effect'), TypeName + ' declares the effect.');
            Assert.IsTrue(Contract.Contains('metering'), TypeName + ' has the metering chapter.');
            Assert.IsTrue(Contract.Contains('related'), TypeName + ' declares the related types.');
            Assert.AreNotEqual('', TextOf(Contract, 'overview'), TypeName + ' declares the overview.');
            if PinnedNoNotesTypes().Contains(TypeName) then
                Assert.IsFalse(Contract.Contains('notes'), TypeName + ' has no notes and an existing test pins that.')
            else
                Assert.AreNotEqual('', TextOf(Contract, 'notes'), TypeName + ' declares the notes.');
            Assert.IsTrue(ArrayOf(Contract, 'related').Count() > 0, TypeName + ' names at least one related type.');
            Assert.IsTrue(ArrayOf(Contract, 'examples').Count() > 0, TypeName + ' declares at least one example.');
            if NoParameterTypes().Contains(TypeName) then
                Assert.IsFalse(Contract.Contains('parameters'), TypeName + ' reads no data key, so it declares no parameters.')
            else
                Assert.IsTrue(ArrayOf(Contract, 'parameters').Count() > 0, TypeName + ' declares its parameters.');
            TypeCount += 1;
        end;
        Assert.IsTrue(TypeCount >= 62, 'Every Inventory type is checked.');
    end;

    /// <summary>The envelope states how subject is used, the version and the content type of the answer.</summary>
    [Test]
    procedure EveryEnvelope_StatesSubjectVersionAndContentType()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Envelope: JsonObject;
        Subject: JsonObject;
        Token: JsonToken;
        TypeName: Text;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Contract.Get('envelope', Token);
            Envelope := Token.AsObject();
            Assert.IsTrue(Envelope.Get('subject', Token), TypeName + ' envelope describes the subject.');
            Subject := Token.AsObject();
            Assert.IsTrue(TextOf(Subject, 'use') in ['required', 'optional', 'notUsed'], TypeName + ' envelope subject use is required, optional or notUsed.');
            Assert.IsTrue(Envelope.Contains('dataRequired'), TypeName + ' envelope states whether data is required.');
            Assert.AreNotEqual('', TextOf(Envelope, 'version'), TypeName + ' envelope states the version.');
            Assert.AreNotEqual('', TextOf(Envelope, 'contentType'), TypeName + ' envelope states the content type.');
        end;
    end;

    /// <summary>Every type that changes data, or previews a change, declares a workflow; only the plain reads may leave it out.</summary>
    [Test]
    procedure EveryChangingType_DeclaresAWorkflow()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Implementation: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Effect: JsonObject;
        Workflow: JsonObject;
        Steps: JsonArray;
        Step: JsonToken;
        Token: JsonToken;
        TypeName: Text;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Implementation := MessageType;
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Contract.Get('effect', Token);
            Effect := Token.AsObject();
            if Contract.Get('workflow', Token) then begin
                Workflow := Token.AsObject();
                Steps := ArrayOf(Workflow, 'steps');
                Assert.IsTrue(Steps.Count() > 0, TypeName + ' workflow has steps.');
                foreach Step in Steps do begin
                    Assert.AreNotEqual('', TextOf(Step.AsObject(), 'messageType'), TypeName + ' workflow step names a message type.');
                    Assert.AreNotEqual('', TextOf(Step.AsObject(), 'purpose'), TypeName + ' workflow step has a purpose.');
                end;
            end else
                Assert.IsTrue(((TextOf(Effect, 'effect') = 'read') and (Implementation.GetMessageDirection() = Enum::"Msg Direction ori"::Outbound)) or PinnedNoWorkflowTypes().Contains(TypeName), TypeName + ' changes or previews data, so it declares a workflow.');
        end;
    end;

    /// <summary>Every error entry carries a machine code that exists, the condition and what to do; native failures declare BusinessCentralError.</summary>
    [Test]
    procedure EveryErrorEntry_CarriesCodeConditionAndFix()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Entry: JsonToken;
        ErrorCodes: List of [Text];
        TypeName: Text;
        EntryCode: Text;
        EntryCount: Integer;
    begin
        ErrorCodes := Enum::"Bifrost Error Code ori".Names();
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Assert.IsTrue(ArrayOf(Contract, 'errors').Count() > 0, TypeName + ' lists its errors.');
            foreach Entry in ArrayOf(Contract, 'errors') do begin
                EntryCode := TextOf(Entry.AsObject(), 'code');
                Assert.AreNotEqual('', EntryCode, TypeName + ' every error entry carries its response code.');
                Assert.IsTrue(ErrorCodes.Contains(EntryCode), TypeName + ' error code ' + EntryCode + ' exists.');
                Assert.AreNotEqual('', TextOf(Entry.AsObject(), 'when'), TypeName + ' error ' + EntryCode + ' states when it is answered.');
                Assert.AreNotEqual('', TextOf(Entry.AsObject(), 'fix'), TypeName + ' error ' + EntryCode + ' states what to do.');
                EntryCount += 1;
            end;
        end;
        Assert.IsTrue(EntryCount >= 59, 'Error entries were checked.');
    end;

    /// <summary>
    /// The direction matches the effect: plain reads are Outbound, changes are Inbound (or Both when a type is used
    /// both ways), and the types that run a request but only read (checks, tests, statistics) stay Inbound; PreviewPost types are Outbound.
    /// A direction is never narrowed: Both is always accepted for a changing type.
    /// </summary>
    [Test]
    procedure EveryType_DirectionMatchesEffect()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Implementation: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        EffectObject: JsonObject;
        Token: JsonToken;
        TypeName: Text;
        EffectKind: Text;
        Direction: Enum "Msg Direction ori";
        DirectionMatches: Boolean;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Implementation := MessageType;
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Contract.Get('effect', Token);
            EffectObject := Token.AsObject();
            EffectKind := TextOf(EffectObject, 'effect');
            Assert.IsTrue(EffectKind in ['read', 'write', 'irreversible'], TypeName + ' effect is read, write or irreversible.');
            Assert.AreNotEqual('', TextOf(EffectObject, 'changes'), TypeName + ' effect states what changes.');
            Assert.IsTrue(TextOf(EffectObject, 'permissionSet') in ['BIFROST Full ori', 'BIFROST Read ori'], TypeName + ' effect.permissionSet holds one assignable permission set ID.');
            Assert.IsTrue(EffectObject.Contains('idempotent'), TypeName + ' effect states whether it is idempotent.');
            Direction := Implementation.GetMessageDirection();
            if EffectKind = 'read' then
                DirectionMatches := (Direction = Enum::"Msg Direction ori"::Outbound) or ((Direction = Enum::"Msg Direction ori"::Inbound) and ReadRequestTypes().Contains(TypeName))
            else
                DirectionMatches := (Direction = Enum::"Msg Direction ori"::Inbound) or (Direction = Enum::"Msg Direction ori"::Both);
            Assert.IsTrue(DirectionMatches, TypeName + ' direction matches the ' + EffectKind + ' effect.');
        end;
    end;

    /// <summary>Every parameter is declared with a name, a JSON type and a description, and every array of objects lists its children.</summary>
    [Test]
    procedure EveryParameter_IsDescribed()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Parameter: JsonToken;
        TypeName: Text;
        ParameterName: Text;
        ParameterCount: Integer;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            foreach Parameter in ArrayOf(Contract, 'parameters') do begin
                ParameterName := TextOf(Parameter.AsObject(), 'name');
                Assert.AreNotEqual('', ParameterName, TypeName + ' parameter has a name.');
                AssertParameterDescribed(Parameter.AsObject(), TypeName, ParameterName);
                ParameterCount += 1;
            end;
        end;
        Assert.IsTrue(ParameterCount >= 59, 'Parameters were checked.');
    end;

    /// <summary>Every response chapter lists fields with a name, a type and a description; every example is a real request and response object.</summary>
    [Test]
    procedure ResponseAndExamples_AreComplete()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        ResponseObject: JsonObject;
        Token: JsonToken;
        Field: JsonToken;
        Example: JsonToken;
        TypeName: Text;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Contract.Get('response', Token);
            ResponseObject := Token.AsObject();
            Assert.IsTrue(ArrayOf(ResponseObject, 'fields').Count() > 0, TypeName + ' response lists fields.');
            foreach Field in ArrayOf(ResponseObject, 'fields') do begin
                Assert.AreNotEqual('', TextOf(Field.AsObject(), 'name'), TypeName + ' response field has a name.');
                Assert.AreNotEqual('', TextOf(Field.AsObject(), 'type'), TypeName + ' response field ' + TextOf(Field.AsObject(), 'name') + ' has a type.');
                Assert.AreNotEqual('', TextOf(Field.AsObject(), 'description'), TypeName + ' response field ' + TextOf(Field.AsObject(), 'name') + ' has a description.');
            end;
            foreach Example in ArrayOf(Contract, 'examples') do begin
                Assert.AreNotEqual('', TextOf(Example.AsObject(), 'title'), TypeName + ' example has a title.');
                Assert.IsTrue(Example.AsObject().Get('request', Token), TypeName + ' example has a request.');
                Assert.IsTrue(Token.IsObject(), TypeName + ' example request is a JSON object.');
                AssertExampleRequest(Token.AsObject(), TypeName);
                Assert.IsTrue(Example.AsObject().Get('response', Token), TypeName + ' example has a response.');
                Assert.IsTrue(Token.IsObject(), TypeName + ' example response is a JSON object.');
            end;
        end;
    end;

    /// <summary>Every related type, and every workflow step, names a message type that exists.</summary>
    [Test]
    procedure RelatedAndWorkflow_NameExistingTypes()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Token: JsonToken;
        Entry: JsonToken;
        TypeNames: List of [Text];
        TypeName: Text;
    begin
        TypeNames := Enum::"Message Type ori".Names();
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            foreach Entry in ArrayOf(Contract, 'related') do begin
                Assert.IsTrue(TypeNames.Contains(TextOf(Entry.AsObject(), 'name')), TypeName + ' related type exists: ' + TextOf(Entry.AsObject(), 'name'));
                Assert.AreNotEqual('', TextOf(Entry.AsObject(), 'useInsteadWhen'), TypeName + ' related type says when to use it.');
            end;
            if Contract.Get('workflow', Token) then
                foreach Entry in ArrayOf(Token.AsObject(), 'steps') do
                    Assert.IsTrue(TypeNames.Contains(TextOf(Entry.AsObject(), 'messageType')), TypeName + ' workflow step type exists: ' + TextOf(Entry.AsObject(), 'messageType'));
        end;
    end;

    /// <summary>Every type has a description, a selection description and keywords in English and in Icelandic, and the Icelandic texts are translated.</summary>
    [Test]
    procedure EveryType_DiscoveryTextsExistInBothLanguages()
    var
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        OriginalLanguage: Integer;
        TypeName: Text;
        EnglishDescription: Text;
        EnglishSelection: Text;
        EnglishKeywords: Text;
        TypeCount: Integer;
    begin
        OriginalLanguage := GlobalLanguage();
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Implementation := MessageType;
            Discovery := MessageType;
            GlobalLanguage(1033);
            EnglishDescription := Implementation.GetDescription();
            EnglishSelection := Discovery.GetSelectionDescription();
            EnglishKeywords := Discovery.GetKeywords();
            GlobalLanguage(1039);
            Assert.AreNotEqual('', EnglishDescription, TypeName + ' has a description.');
            Assert.AreNotEqual('', EnglishSelection, TypeName + ' has a selection description.');
            Assert.AreNotEqual('', EnglishKeywords, TypeName + ' has keywords.');
            Assert.AreNotEqual('', Implementation.GetDescription(), TypeName + ' has an Icelandic description.');
            Assert.AreNotEqual(EnglishDescription, Implementation.GetDescription(), TypeName + ' description is translated.');
            Assert.AreNotEqual(EnglishSelection, Discovery.GetSelectionDescription(), TypeName + ' selection description is translated.');
            Assert.AreNotEqual(EnglishKeywords, Discovery.GetKeywords(), TypeName + ' keywords are translated.');
            GlobalLanguage(OriginalLanguage);
            TypeCount += 1;
        end;
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(TypeCount >= 62, 'Every Inventory type is checked.');
    end;

    /// <summary>Every help chapter names permissions by their display names and contains no AL object or internal procedure reference.</summary>
    [Test]
    procedure NotesAndOverview_NameNoAlObjects()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        Contract: JsonObject;
        TypeName: Text;
    begin
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            AssertHelpTokenNamesNoAlObject(Contract.AsToken(), TypeName);
            Implementation := MessageType;
            Discovery := MessageType;
            AssertNamesNoAlObject(Implementation.GetDescription(), TypeName + ' description');
            AssertNamesNoAlObject(Discovery.GetSelectionDescription(), TypeName + ' selection description');
            AssertNamesNoAlObject(Discovery.GetKeywords(), TypeName + ' keywords');
        end;
    end;

    /// <summary>Issue152 AC2: the guard rejects internal identifiers without rejecting ordinary words.</summary>
    [Test]
    procedure Scenario_AC02_HelpGuard_RejectsInternalNames()
    begin
        // Issue152 AC02 | Time: no date dependency | Risk: pure metadata guard.
        Assert.AreNotEqual('', FindAlReference('Assign BIFROST InvPost ori.'), 'Internal permission names are rejected.');
        Assert.AreNotEqual('', FindAlReference('Run report 795.'), 'Numbered reports are rejected.');
        Assert.AreNotEqual('', FindAlReference('Calls Item Jnl.-Post Line.'), 'Internal procedure names are rejected.');
        Assert.AreNotEqual('', FindAlReference('BIFROST Read ori'), 'A permission name at the end is rejected.');
        Assert.AreEqual('', FindAlReference('Read the original order and assign Inv. Posting Gate.'), 'Ordinary words and display captions are accepted.');
    end;

    /// <summary>Issue152 AC2 item 4: read-only tracking and statistics help does not promise inputs or answer fields that do not exist.</summary>
    [Test]
    procedure Scenario_AC02_ReadHelp_PromisesNothingMissing()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ContractText: Text;
    begin
        // Issue152 AC02 | Time: no date dependency | Risk: metadata only, no data touched.
        ContractMgt.GetContract("Message Type ori"::"Inventory.Tracking.Get", Contract);
        Contract.WriteTo(ContractText);
        Assert.IsFalse(LowerCase(ContractText).Contains('quantity is'), 'Tracking.Get declares no quantity input, so its errors do not mention one.');
        Assert.IsFalse(LowerCase(ContractText).Contains('selection and quantity'), 'Tracking.Get errors do not advise correcting a quantity.');
        Clear(Contract);
        ContractMgt.GetContract("Message Type ori"::"Inventory.TransferOrder.Statistics", Contract);
        Contract.WriteTo(ContractText);
        Assert.IsFalse(LowerCase(ContractText).Contains('reservation state'), 'TransferOrder.Statistics answers no reservation state, so help does not promise one.');
    end;

    /// <summary>Issue152 AC2: examples for option definitions describe the values actually requested.</summary>
    [Test]
    procedure Scenario_AC02_OptionExample_IncludesCreatedValues()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ExampleToken: JsonToken;
        ExampleObject: JsonObject;
        Response: JsonObject;
    begin
        // Issue152 AC02 | Time: no date dependency | Risk: metadata only, no attribute writes.
        ContractMgt.GetContract("Message Type ori"::"Inventory.AttributeDefinition.Create", Contract);
        ArrayOf(Contract, 'examples').Get(0, ExampleToken);
        ExampleObject := ExampleToken.AsObject();
        ExampleObject.Get('response', ExampleToken);
        Response := ExampleToken.AsObject();
        Assert.AreEqual(2, ArrayOf(Response, 'createdValues').Count(), 'The two requested option values appear in the example response.');
    end;

    /// <summary>Issue152 AC3: a disabled domain directs the caller to its administrator and supported setup page.</summary>
    [Test]
    procedure Scenario_AC03_DisabledDomain_OnlyHidesType()
    var
        InventorySetup: Record "Inventory Setup ori";
        TempArgument: Record "Message Argument ori" temporary;
        DomainGate: Codeunit "Inventory Domain Gate ori";
        OriginalLanguage: Integer;
        Pass: Integer;
    begin
        // Issue152 AC03, narrowed by the Issue36 ruling (Gunnar 18.11.2026): a disabled domain only makes IsEnabled answer false;
        // the execution gate keeps checking permissions and never refuses for the domain, in 1033 and 1039.
        InventorySetup.InsertIfNotExists();
        InventorySetup.Attributes := false;
        InventorySetup.Modify(true);
        OriginalLanguage := GlobalLanguage();
        for Pass := 1 to 2 do begin
            if Pass = 1 then
                GlobalLanguage(1033)
            else
                GlobalLanguage(1039);
            Clear(TempArgument);
            TempArgument.DeleteAll();
            TempArgument.Init();
            TempArgument.Version := "Message Version ori"::"1.0";
            TempArgument.Insert(true);
            Assert.IsFalse(DomainGate.IsEnabled("Inventory Domain ori"::Attributes, Database::Item, false, false), 'A disabled domain hides the type.');
            Assert.IsTrue(DomainGate.AssertEnabled(TempArgument, "Inventory Domain ori"::Attributes, Database::Item, false, false), 'A disabled domain does not refuse execution.');
        end;
        GlobalLanguage(OriginalLanguage);
    end;

    /// <summary>Issue36 (Gunnar ruling 18.11.2026): with every domain off, every Inventory type stays registered and only answers IsEnabled false; execution is never refused for the domain.</summary>
    [Test]
    procedure Scenario_Issue36_EveryTypeWithDomainsOff_OnlyIsEnabledChanges()
    var
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
        MessageType: Enum "Message Type ori";
        TypeName: Text;
        Offenders: Text;
        PinnedCount: Integer;
        GatedCount: Integer;
        ItemCount: Integer;
        LedgerCount: Integer;
        TypeCount: Integer;
    begin
        // Issue36 Gate | Time: no date dependency | Risk: setup changes are rolled back by the test runner.
        DisableEveryDomain();
        ItemCount := Item.Count();
        LedgerCount := ItemLedgerEntry.Count();
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            if NoDomainTypes().Contains(TypeName) then
                PinnedCount += 1
            else
                CheckDomainOnlyHides(MessageType, TypeName, Offenders, GatedCount);
            TypeCount += 1;
        end;
        Assert.AreEqual(NoDomainTypes().Count(), PinnedCount, 'Every type pinned as outside the Issue36 domains still exists.');
        Assert.AreEqual('', Offenders, 'Every gated type answers IsEnabled false and is not refused for its domain.');
        Assert.IsTrue(TypeCount >= 62, 'Every Inventory type is checked.');
        Assert.AreEqual(TypeCount - PinnedCount, GatedCount, 'Every type outside the pinned list is checked.');
        Assert.AreEqual(ItemCount, Item.Count(), 'An empty request created or deleted no item.');
        Assert.AreEqual(LedgerCount, ItemLedgerEntry.Count(), 'An empty request posted no item ledger entry.');
    end;

    /// <summary>Issue36 Setup: the domain switches are stored per company and every switch is a Boolean.</summary>
    [Test]
    procedure Scenario_Issue36_SetupIsPerCompanyBooleanSwitches()
    var
        TableMetadata: Record "Table Metadata";
        Field: Record Field;
    begin
        // Issue36 Setup | Time: no date dependency | Risk: read-only metadata check.
        TableMetadata.Get(Database::"Inventory Setup ori");
        Assert.IsTrue(TableMetadata.DataPerCompany, 'Inventory Setup is company-scoped.');
        Field.SetRange(TableNo, Database::"Inventory Setup ori");
        Field.SetRange("No.", 10, 1999999999);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        Assert.IsTrue(Field.Count() >= 11, 'Every issue domain has a switch.');
        if Field.FindSet() then
            repeat
                Assert.AreEqual(Field.Type::Boolean, Field.Type, Field.FieldName + ' is a domain switch.');
            until Field.Next() = 0;
    end;

    /// <summary>Issue152 AC2: former text-only missing-parameter responses match their help code.</summary>
    [Test]
    procedure Scenario_AC02_ExplicitMissingParameters_AreCoded()
    var
        Setup: Record "Inventory Setup ori";
        Request: JsonObject;
    begin
        // Time: none | Risk: metadata alone previously advertised codes absent from runtime.
        Setup.InsertIfNotExists();
        Setup.Reclassification := true;
        Setup."Item Tracking" := true;
        Setup."Item Application" := true;
        Setup.Modify(true);
        AssertRuntimeError("Message Type ori"::"Inventory.Reclassification.Check", Request, 'MissingParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.Tracking.Assign", Request, 'MissingParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.Tracking.Delete", Request, 'MissingParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.ItemApplication.Reapply", Request, 'MissingParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.ItemApplication.Unapply", Request, 'MissingParameter');
    end;

    /// <summary>Issue152 AC2: an owned non-transfer template returns the documented precondition code.</summary>
    [Test]
    procedure Scenario_AC02_ReclassWrongTemplate_IsCoded()
    var
        Setup: Record "Inventory Setup ori";
        JournalTemplate: Record "Item Journal Template";
        LibraryInventory: Codeunit "Library - Inventory";
        Request: JsonObject;
    begin
        // Time: none | Risk: runtime and help disagree; owned template rolls back with the test.
        Setup.InsertIfNotExists();
        Setup.Reclassification := true;
        Setup.Modify(true);
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalTemplate.Type::Item);
        Request.Add('templateName', JournalTemplate.Name);
        Request.Add('batchName', 'OWNED');
        AssertRuntimeError("Message Type ori"::"Inventory.Reclassification.Check", Request, 'PreconditionFailed');
    end;

    /// <summary>Issue152 AC2: a deleted owned template returns the documented not-found code.</summary>
    [Test]
    procedure Scenario_AC02_ReclassMissingTemplate_IsCoded()
    var
        Setup: Record "Inventory Setup ori";
        JournalTemplate: Record "Item Journal Template";
        LibraryInventory: Codeunit "Library - Inventory";
        Request: JsonObject;
    begin
        // Time: none | Risk: no customer fixture; create/delete our own unique template.
        Setup.InsertIfNotExists();
        Setup.Reclassification := true;
        Setup.Modify(true);
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalTemplate.Type::Transfer);
        Request.Add('templateName', JournalTemplate.Name);
        Request.Add('batchName', 'OWNED');
        JournalTemplate.Delete(true);
        AssertRuntimeError("Message Type ori"::"Inventory.Reclassification.Check", Request, 'RecordNotFound');
    end;

    /// <summary>Issue152 AC2: a caught native validation error carries BusinessCentralError, matching help.</summary>
    [Test]
    procedure Scenario_AC02_NativeValidation_IsCoded()
    var
        FromLocation: Record Location;
        ToLocation: Record Location;
        InTransitLocation: Record Location;
        Item: Record Item;
        TransferHeader: Record "Transfer Header";
        Helper: Codeunit "Transfer Order Test Helper";
        Request: JsonObject;
    begin
        // Time: none | Risk: Business Central itself refuses to release an order without an in-transit code (#347: our
        // own refusals in Inventory.Price.Update have their own codes now, so they no longer prove this).
        Helper.SetupLocationsAndItem(FromLocation, ToLocation, InTransitLocation, Item, 10);
        Helper.CreateTransferHeader(TransferHeader, FromLocation.Code, ToLocation.Code, InTransitLocation.Code);
        Helper.CreateTransferLine(TransferHeader, Item."No.", 1);
        TransferHeader."In-Transit Code" := '';
        TransferHeader.Modify(false);
        Request.Add('documentNo', TransferHeader."No.");
        AssertRuntimeError("Message Type ori"::"Inventory.TransferOrder.Release", Request, 'BusinessCentralError');
        TransferHeader.Get(TransferHeader."No.");
        Assert.AreEqual(TransferHeader.Status::Open, TransferHeader.Status, 'The refused order stays open.');
    end;

    /// <summary>Issue384: Foundation refuses an undeclared key for every type that is not read only, so help lists that code.</summary>
    [Test]
    procedure Scenario_384_EveryChangingType_ErrorsListUnknownParameter()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        EffectObject: JsonObject;
        Token: JsonToken;
        Entry: JsonToken;
        Offenders: Text;
        ChangingCount: Integer;
        Found: Integer;
    begin
        // Issue384 | Time: no date dependency | Risk: metadata only, no data touched.
        foreach MessageType in InventoryTypes() do begin
            Clear(Contract);
            ContractMgt.GetContract(MessageType, Contract);
            Contract.Get('effect', Token);
            EffectObject := Token.AsObject();
            if TextOf(EffectObject, 'effect') <> 'read' then begin
                ChangingCount += 1;
                Found := 0;
                foreach Entry in ArrayOf(Contract, 'errors') do
                    if TextOf(Entry.AsObject(), 'code') = 'UnknownParameter' then
                        Found += 1;
                if Found <> 1 then
                    Offenders += TypeNameOf(MessageType) + ' (' + Format(Found) + '); ';
            end;
        end;
        Assert.IsTrue(ChangingCount >= 7, 'The changing types are checked.');
        Assert.AreEqual('', Offenders, 'Every changing type lists UnknownParameter exactly once.');
    end;

    /// <summary>Issue384: the seven reported types refuse an unknown key with the code that their help lists.</summary>
    [Test]
    procedure Scenario_384_ReportedTypes_RefuseUnknownKey()
    var
        Request: JsonObject;
    begin
        // Issue384 | Time: no date dependency | Risk: the refusal happens before execution, no data touched.
        Request.Add('bogusParam', 1);
        AssertRuntimeError("Message Type ori"::"Inventory.PhysInventoryOrder.Create", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.PhysInventoryOrder.Finish", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.PhysInventoryOrder.Post", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.Tracking.Assign", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Inventory.Tracking.Delete", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Purchase.Requisition.Calculate", Request, 'UnknownParameter');
        AssertRuntimeError("Message Type ori"::"Purchase.Requisition.CarryOut", Request, 'UnknownParameter');
    end;

    local procedure AssertRuntimeError(MessageType: Enum "Message Type ori"; Request: JsonObject; ExpectedCode: Text)
    var
        Helper: Codeunit "Assembly Order Test Helper";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Response: JsonObject;
        Contract: JsonObject;
        Entry: JsonToken;
        Documented: Boolean;
    begin
        Helper.ProcessMessage(MessageType, Request, Response);
        Assert.AreEqual('Error', TextOf(Response, 'status'), 'The runtime returns an error before changing business data.');
        Assert.AreEqual(ExpectedCode, TextOf(Response, 'code'), TypeNameOf(MessageType) + ' runtime carries the expected machine code.');
        Assert.AreNotEqual('', TextOf(Response, 'error'), 'The existing human-readable error is retained.');
        ContractMgt.GetContract(MessageType, Contract);
        foreach Entry in ArrayOf(Contract, 'errors') do
            Documented := Documented or (TextOf(Entry.AsObject(), 'code') = ExpectedCode);
        Assert.IsTrue(Documented, TypeNameOf(MessageType) + ' help documents the actual runtime code.');
    end;

    local procedure AssertParameterDescribed(Parameter: JsonObject; TypeName: Text; ParameterName: Text)
    var
        Child: JsonToken;
        Items: JsonToken;
        JsonType: Text;
    begin
        JsonType := TextOf(Parameter, 'type');
        Assert.AreNotEqual('', JsonType, TypeName + ' parameter ' + ParameterName + ' has a type.');
        Assert.IsTrue(JsonType in ['string', 'number', 'integer', 'decimal', 'boolean', 'object', 'array'], TypeName + ' parameter ' + ParameterName + ' has a JSON type: ' + JsonType);
        Assert.AreNotEqual('', TextOf(Parameter, 'description'), TypeName + ' parameter ' + ParameterName + ' has a description.');
        if JsonType = 'array' then
            if Parameter.Get('items', Items) then begin
                Assert.IsTrue(TextOf(Items.AsObject(), 'type') in ['string', 'number', 'integer', 'decimal', 'boolean'], TypeName + ' scalar array parameter ' + ParameterName + ' declares its item type.');
                AssertParameterDescribed(Items.AsObject(), TypeName, ParameterName + '[]');
            end else
                if not ScalarArrayParameters().Contains(TypeName + '|' + ParameterName) then
                    Assert.IsTrue(ArrayOf(Parameter, 'children').Count() > 0, TypeName + ' array parameter ' + ParameterName + ' lists its children.');
        foreach Child in ArrayOf(Parameter, 'children') do
            AssertParameterDescribed(Child.AsObject(), TypeName, ParameterName + '.' + TextOf(Child.AsObject(), 'name'));
    end;

    local procedure AssertExampleRequest(Request: JsonObject; TypeName: Text)
    var
        RequestKey: Text;
        RequestType: Text;
    begin
        foreach RequestKey in Request.Keys() do
            Assert.IsTrue(RequestKey in ['type', 'subject', 'data'], TypeName + ' example request key ' + RequestKey + ' is part of the request envelope.');
        RequestType := TextOf(Request, 'type');
        if TypeName in ['Inventory.PhysInventory.Record', 'Inventory.PhysInventory.RecordCount'] then
            Assert.IsTrue(RequestType in ['Inventory.PhysInventory.Record', 'Inventory.PhysInventory.RecordCount'], TypeName + ' example request names Record or RecordCount.')
        else
            Assert.AreEqual(TypeName, RequestType, TypeName + ' example request names its own type.');
    end;

    local procedure AssertHelpTokenNamesNoAlObject(Token: JsonToken; Context: Text)
    var
        ObjectValue: JsonObject;
        Child: JsonToken;
        PropertyName: Text;
    begin
        if Token.IsObject() then begin
            ObjectValue := Token.AsObject();
            // effect.permissionSet is a structured contract field that keeps the assignable permission set ID (Issue152 story revision 05.11.2026); every other field is help text.
            foreach PropertyName in ObjectValue.Keys() do
                if PropertyName <> 'permissionSet' then begin
                    ObjectValue.Get(PropertyName, Child);
                    AssertHelpTokenNamesNoAlObject(Child, Context + '.' + PropertyName);
                end;
            exit;
        end;
        if Token.IsArray() then begin
            foreach Child in Token.AsArray() do
                AssertHelpTokenNamesNoAlObject(Child, Context);
            exit;
        end;
        if not Token.AsValue().IsNull() then
            AssertNamesNoAlObject(Token.AsValue().AsText(), Context);
    end;

    local procedure AssertNamesNoAlObject(HelpText: Text; Context: Text)
    var
        Forbidden: Text;
    begin
        Forbidden := FindAlReference(HelpText);
        Assert.AreEqual('', Forbidden, Context + ' names an AL object or internal procedure: "' + Forbidden + '"');
    end;

    local procedure FindAlReference(HelpText: Text): Text
    var
        Lowered: Text;
        Fragment: Text;
        ObjectWord: Text;
    begin
        Lowered := LowerCase(HelpText);
        if Lowered.EndsWith(' ori') then
            exit(' ori');
        foreach Fragment in ForbiddenFragments() do
            if Lowered.Contains(LowerCase(Fragment)) then
                exit(Fragment);
        foreach ObjectWord in ObjectWords() do begin
            Fragment := NumberedObject(Lowered, ObjectWord);
            if Fragment <> '' then
                exit(Fragment);
        end;
        exit('');
    end;

    local procedure ForbiddenFragments() Fragments: List of [Text]
    begin
        Fragments.Add('codeunit');
        Fragments.Add('Impl ori');
        Fragments.Add('Helper ori');
        Fragments.Add('Context ori');
        Fragments.Add('Lookup ori');
        Fragments.Add('Parts ori');
        Fragments.Add('Gate ori');
        Fragments.Add('Process ori');
        Fragments.Add('Dispatcher.');
        Fragments.Add(' ori ');
        Fragments.Add(' ori.');
        Fragments.Add(' ori,');
        Fragments.Add(' ori)');
        Fragments.Add('Item Jnl.-Post');
        Fragments.Add('Assembly-Post.');
        Fragments.Add('OmitCommit');
        Fragments.Add('BC report');
        Fragments.Add('BC table');
        Fragments.Add('BC page');
    end;

    local procedure ObjectWords() Words: List of [Text]
    begin
        Words.Add('report ');
        Words.Add('table ');
        Words.Add('page ');
        Words.Add('xmlport ');
        Words.Add('query ');
    end;

    local procedure NumberedObject(Lowered: Text; ObjectWord: Text): Text
    var
        Position: Integer;
        Offset: Integer;
        NextChar: Text;
    begin
        Offset := 0;
        Position := StrPos(Lowered, ObjectWord);
        while Position > 0 do begin
            NextChar := CopyStr(Lowered, Offset + Position + StrLen(ObjectWord), 1);
            if (NextChar <> '') and (StrPos('0123456789', NextChar) > 0) then
                exit(CopyStr(Lowered, Offset + Position, StrLen(ObjectWord) + 5));
            Offset += Position + StrLen(ObjectWord) - 1;
            Position := StrPos(CopyStr(Lowered, Offset + 1), ObjectWord);
        end;
        exit('');
    end;

    local procedure InventoryTypes() Types: List of [Enum "Message Type ori"]
    var
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
    begin
        Names := Enum::"Message Type ori".Names();
        Ordinals := Enum::"Message Type ori".Ordinals();
        for Index := 1 to Names.Count() do
            if (Ordinals.Get(Index) >= AppRangeFrom()) and (Ordinals.Get(Index) <= AppRangeTo()) then
                Types.Add(Enum::"Message Type ori".FromInteger(Ordinals.Get(Index)));
    end;

    /// <summary>The first value of the object range of this app: every message type of this app has its implementation id as value.</summary>
    local procedure AppRangeFrom(): Integer
    begin
        exit(10076835);
    end;

    /// <summary>The last value of the object range of this app.</summary>
    local procedure AppRangeTo(): Integer
    begin
        exit(10077034);
    end;

    local procedure TypeNameOf(MessageType: Enum "Message Type ori"): Text
    begin
        exit(Enum::"Message Type ori".Names().Get(Enum::"Message Type ori".Ordinals().IndexOf(MessageType.AsInteger())));
    end;

    /// <summary>Types that run as an Inbound request but only read: checks, tests and statistics.</summary>
    local procedure ReadRequestTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.AssemblyOrder.Statistics');
        Names.Add('Inventory.CostToGL.Test');
        Names.Add('Inventory.PhysInventory.Check');
        Names.Add('Inventory.Reclassification.Check');
        Names.Add('Inventory.TransferOrder.Statistics');
        Names.Add('Inventory.Transfer.UndoReceipt');
    end;

    /// <summary>Types that read no data key beyond the identifiers of their target, so they declare no parameters.</summary>
    local procedure NoParameterTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.Period.Get');
        Names.Add('Inventory.TransferOrder.Release');
        Names.Add('Inventory.TransferOrder.Reopen');
        Names.Add('Inventory.TransferOrder.Statistics');
        Names.Add('Inventory.AssemblyOrder.RefreshLines');
        Names.Add('Inventory.AssemblyOrder.Release');
        Names.Add('Inventory.AssemblyOrder.Reopen');
        Names.Add('Inventory.AssemblyOrder.Statistics');
    end;

    /// <summary>Array parameters whose items are plain values, so they have no children.</summary>
    local procedure ScalarArrayParameters() Names: List of [Text]
    begin
        Names.Add('Sales.Shipment.Undo|lineNos');
        Names.Add('Purchase.Receipt.Undo|lineNos');
        Names.Add('Purchase.PurchaseInvoice.GetReceiptLines|receiptNos');
        Names.Add('Inventory.Tracking.Delete|entryNos');
        Names.Add('Inventory.Attribute.Get|attributeNames');
        Names.Add('Inventory.Attribute.Get|attributeIds');
        Names.Add('Inventory.AttributeDefinition.Create|optionValues');
        Names.Add('Inventory.AvailabilityByPeriod.Get|items');
        Names.Add('Inventory.Transfer.UndoShipment|lineNos');
        Names.Add('Inventory.PhysInventory.Check|lineSystemIds');
        Names.Add('Inventory.PhysInventory.PreviewPost|lineSystemIds');
        Names.Add('Inventory.PhysInventory.Post|lineSystemIds');
        Names.Add('Inventory.Reclassification.Check|lineSystemIds');
        Names.Add('Inventory.Reclassification.PreviewPost|lineSystemIds');
        Names.Add('Inventory.Reclassification.Post|lineSystemIds');
        Names.Add('Sales.SalesInvoice.GetShipmentLines|shipmentNos');
    end;

    /// <summary>
    /// Chapters that an existing test in Inventory Contract Batch Tests pins as absent. They are listed here, not
    /// fixed, because that test may not be loosened in this change: it asserts the absence of the chapter.
    /// </summary>
    local procedure PinnedNoTargetTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.AttributeDefinition.Create');
    end;

    local procedure PinnedNoNotesTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.Attribute.Get');
        Names.Add('Inventory.AttributeDefinition.Create');
        Names.Add('Inventory.CostToGL.Test');
    end;

    local procedure PinnedNoWorkflowTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.AdjustCost.Run');
        Names.Add('Inventory.CostToGL.Post');
        Names.Add('Inventory.Attribute.Create');
        Names.Add('Inventory.Attribute.Update');
        Names.Add('Inventory.AttributeDefinition.Create');
    end;

    local procedure CheckDomainOnlyHides(MessageType: Enum "Message Type ori"; TypeName: Text; var Offenders: Text; var GatedCount: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        DomainCheck: Codeunit "Inv. MCP Fixture ori";
        Implementation: Interface "Msg Interface ori";
        Request: JsonObject;
        Payload: Text;
    begin
        Implementation := MessageType;
        if Implementation.IsEnabled() then
            Offenders += TypeName + ' (IsEnabled while every domain is off); ';
        Clear(TempArgument);
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        Clear(Request);
        TempArgument.SetRequestJson(Request);
        // The empty request meets the normal licence, permission or validation checks; none may be a domain-disabled refusal.
        if TryExecute(Implementation, TempArgument) then
            TempArgument.GetResponseJson().WriteTo(Payload)
        else
            Payload := GetLastErrorText();
        if DomainCheck.IsDomainRefusal(Payload) then
            Offenders += TypeName + ' (domain refusal: ' + Payload + '); ';
        GatedCount += 1;
    end;

    /// <summary>Types added after Issue36 that belong to none of its domains; they are not gated by Inventory Setup. A new type must be gated or added here.</summary>
    local procedure NoDomainTypes() Names: List of [Text]
    begin
        Names.Add('Inventory.ItemUnitOfMeasure.Create');
        Names.Add('Inventory.ItemUnitOfMeasure.Get');
        Names.Add('Inventory.ItemVariant.Create');
        Names.Add('Inventory.ItemVariant.Get');
        Names.Add('Purchase.PurchaseInvoice.GetReceiptLines');
        Names.Add('Purchase.Receipt.Undo');
        Names.Add('Purchase.Requisition.CarryOut');
        Names.Add('Purchase.Requisition.Calculate');
        Names.Add('Sales.ReturnOrder.CreateFromPosted');
        Names.Add('Sales.SalesInvoice.GetShipmentLines');
        Names.Add('Sales.Shipment.Undo');
    end;

    [TryFunction]
    local procedure TryExecute(Implementation: Interface "Msg Interface ori"; var Argument: Record "Message Argument ori" temporary)
    begin
        Implementation.ExecuteBifrostTask(Argument);
    end;

    local procedure DisableEveryDomain()
    var
        InventorySetup: Record "Inventory Setup ori";
        RecRef: RecordRef;
        FieldRef: FieldRef;
        Index: Integer;
    begin
        InventorySetup.InsertIfNotExists();
        RecRef.Open(Database::"Inventory Setup ori");
        RecRef.FindFirst();
        for Index := 1 to RecRef.FieldCount() do begin
            FieldRef := RecRef.FieldIndex(Index);
            if (FieldRef.Number() >= 10) and (FieldRef.Type() = FieldType::Boolean) then
                FieldRef.Value := false;
        end;
        RecRef.Modify(false);
        RecRef.Close();
    end;

    local procedure TextOf(Source: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not Source.Get(KeyName, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        if Token.AsValue().IsNull() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure ArrayOf(Source: JsonObject; KeyName: Text) Result: JsonArray
    var
        Token: JsonToken;
    begin
        if not Source.Get(KeyName, Token) then
            exit;
        if Token.IsArray() then
            Result := Token.AsArray();
    end;

    /// <summary>
    /// Issue272 AC1 and Issue346: a turned-off domain never refuses execution (#267), so no help chapter of any
    /// message type of this app describes it as a refusal or as a requirement, in English and in an Icelandic session.
    /// </summary>
    [Test]
    procedure Scenario_272_AC01_ErrorsListNoDomainOffRefusal()
    var
        MessageType: Enum "Message Type ori";
        Phrases: List of [Text];
        Offenders: Text;
        SavedLanguage: Integer;
    begin
        // Issue346 AC04 | Time: no date dependency | Risk: metadata only, no data touched.
        Assert.IsTrue(InventoryTypes().Count() > 0, 'The message types of this app are found.');
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Phrases := DomainRequirementPhrases();
        Assert.IsTrue(Phrases.Contains('enable transfer orders'), 'The phrases cover the English domain captions.');
        foreach MessageType in InventoryTypes() do begin
            GlobalLanguage(1033);
            CollectDomainRequirements(MessageType, '1033', Phrases, Offenders);
            GlobalLanguage(1039);
            CollectDomainRequirements(MessageType, '1039', Phrases, Offenders);
        end;
        GlobalLanguage(SavedLanguage);
        Assert.AreEqual('', Offenders, 'No help chapter may require a domain to be turned on.');
    end;

    local procedure CollectDomainRequirements(MessageType: Enum "Message Type ori"; Language: Text; Phrases: List of [Text]; var Offenders: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ContractText: Text;
        TypeName: Text;
        Phrase: Text;
        Position: Integer;
    begin
        TypeName := TypeNameOf(MessageType) + ' ' + Language;
        ContractMgt.GetContract(MessageType, Contract);
        if ArrayOf(Contract, 'errors').Count() = 0 then
            Offenders += TypeName + ' (no errors); ';
        if (ArrayOf(ObjectOf(Contract, 'effect'), 'preconditions').Count() = 0) and not TypesWithoutPreconditions().Contains(TypeNameOf(MessageType)) then
            Offenders += TypeName + ' (no preconditions); ';
        Contract.WriteTo(ContractText);
        ContractText := LowerCase(ContractText);
        // The two correct statements about domains: what the switch does, and the permissions of a domain.
        ContractText := ContractText.Replace(LowerCase(DomainListingGuidanceTok), '');
        ContractText := ContractText.Replace('domain or native table permissions', '');
        foreach Phrase in Phrases do begin
            Position := StrPos(ContractText, Phrase);
            if Position > 0 then
                Offenders += TypeName + ' (' + CopyStr(ContractText, MaxValue(1, Position - 60), 100) + '); ';
        end;
    end;

    /// <summary>Types whose effect chapter listed no preconditions before Issue346; every other type keeps at least one.</summary>
    local procedure TypesWithoutPreconditions() Names: List of [Text]
    begin
        Names.Add('Inventory.AvailabilityByEvent.Get');
        Names.Add('Inventory.Valuation.Get');
        Names.Add('Inventory.Reclassification.Check');
        Names.Add('Inventory.Transfer.UndoReceipt');
        Names.Add('Inventory.Reclassification.Post');
        Names.Add('Inventory.Period.Get');
        Names.Add('Inventory.Period.Close');
        Names.Add('Inventory.Period.Reopen');
        Names.Add('Inventory.TransferOrder.Ship');
        Names.Add('Inventory.TransferOrder.Receive');
        Names.Add('Inventory.ItemCategory.Get');
        Names.Add('Inventory.ItemCharge.Get');
        Names.Add('Inventory.ItemReference.Resolve');
        Names.Add('Inventory.ItemReference.Set');
        Names.Add('Inventory.ItemSubstitution.Get');
        Names.Add('Inventory.PhysInventory.Calculate');
        Names.Add('Inventory.PhysInventory.Post');
        Names.Add('Inventory.PhysInventory.Check');
        Names.Add('Inventory.PhysInventory.PreviewPost');
        Names.Add('Inventory.PhysInventory.RecordCount');
        Names.Add('Inventory.PhysInventory.Record');
        Names.Add('Inventory.Reclassification.PreviewPost');
        Names.Add('Inventory.TrackingAvailability.Get');
        Names.Add('Inventory.Tracking.Get');
        Names.Add('Inventory.PhysInventoryOrder.Create');
        Names.Add('Inventory.PhysInventoryOrder.Finish');
        Names.Add('Inventory.PhysInventoryOrder.Post');
        Names.Add('Inventory.CycleCount.Calculate');
        Names.Add('Inventory.ItemVariant.Get');
        Names.Add('Inventory.TrackingInfo.Get');
        Names.Add('Inventory.PlanningWorksheet.Calculate');
        Names.Add('Inventory.ItemUnitOfMeasure.Get');
        Names.Add('Sales.Shipment.Undo');
        Names.Add('Purchase.Receipt.Undo');
    end;

    /// <summary>
    /// Wording that makes a domain switch a requirement or a recovery step. Help chapters are English only, so call this
    /// with GlobalLanguage 1033: the instruction to enable a domain is built from the English caption of every domain.
    /// </summary>
    local procedure DomainRequirementPhrases() Phrases: List of [Text]
    var
        Domain: Enum "Inventory Domain ori";
        DomainOrdinal: Integer;
    begin
        foreach DomainOrdinal in Domain.Ordinals() do begin
            Domain := "Inventory Domain ori".FromInteger(DomainOrdinal);
            Phrases.Add('enable ' + LowerCase(Format(Domain)));
            Phrases.Add('turn on ' + LowerCase(Format(Domain)));
        end;
        Phrases.Add('domain');
        Phrases.Add('costing is ');
        Phrases.Add('costing must be');
        Phrases.Add('availability is disabled');
        Phrases.Add('item tracking is enabled');
        Phrases.Add('item tracking is turned');
    end;

    local procedure MaxValue(First: Integer; Second: Integer): Integer
    begin
        if First > Second then
            exit(First);
        exit(Second);
    end;

    local procedure ObjectOf(Source: JsonObject; KeyName: Text) Result: JsonObject
    var
        Token: JsonToken;
    begin
        if not Source.Get(KeyName, Token) then
            exit;
        if Token.IsObject() then
            Result := Token.AsObject();
    end;
}
