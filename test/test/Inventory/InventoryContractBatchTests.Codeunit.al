namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Journal;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;

/// <summary>Verifies the Msg Contract and Msg Discovery rollout for all Inventory message types.</summary>
codeunit 96921 "Inventory Contract Batch Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        DomainSetup: Codeunit "Inventory Test Library ori";
        LibraryAssert: Codeunit System.TestLibraries.Utilities."Library Assert";
        SessionLanguageId: Integer;

    [Test]
    procedure CurrentNotes_ReplacePreviousOutput()
    var
        CalculateImpl: Codeunit "Phys. Inv. Calc Impl ori";
        PreviewImpl: Codeunit "Phys. Inv. Preview Impl ori";
        TrackingImpl: Codeunit "Tracking Avail. Get Impl ori";
        Notes: Text;
    begin
        InitializeLanguage();
        Notes := 'Previous message notes';
        LibraryAssert.IsTrue(CalculateImpl.GetNotes(Notes), 'Calculate publishes its current behavior.');
        LibraryAssert.AreNotEqual('', Notes, 'Calculate notes must describe the operation.');
        LibraryAssert.IsFalse(Notes.Contains('Previous message notes'), 'Calculate must replace previous output.');
        Notes := 'Previous message notes';
        LibraryAssert.IsTrue(PreviewImpl.GetNotes(Notes), 'Preview publishes its current behavior.');
        LibraryAssert.AreNotEqual('', Notes, 'Preview notes must describe the operation.');
        LibraryAssert.IsFalse(Notes.Contains('Previous message notes'), 'Preview must replace previous output.');
        Notes := 'Previous message notes';
        LibraryAssert.IsTrue(TrackingImpl.GetNotes(Notes), 'Tracking publishes its current behavior.');
        LibraryAssert.AreNotEqual('', Notes, 'Tracking notes must describe the operation.');
        LibraryAssert.IsFalse(Notes.Contains('Previous message notes'), 'Tracking must replace previous output.');
    end;

    [Test]
    procedure ScopedCatalogue_UsesIcelandicAt1039()
    var
        MessageType: Enum "Message Type ori";
        MessageImpl: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        TypeNames: List of [Text];
        TypeName: Text;
        EnglishDescription: Text;
        EnglishKeywords: Text;
        EnglishSelection: Text;
        IcelandicDescription: Text;
        IcelandicKeywords: Text;
        IcelandicSelection: Text;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        TypeNames.Add('Inventory.AssemblyOrder.Create');
        TypeNames.Add('Inventory.AssemblyOrder.Post');
        TypeNames.Add('Inventory.AssemblyOrder.PreviewPost');
        TypeNames.Add('Inventory.AssemblyOrder.RefreshLines');
        TypeNames.Add('Inventory.AssemblyOrder.Release');
        TypeNames.Add('Inventory.AssemblyOrder.Reopen');
        TypeNames.Add('Inventory.AssemblyOrder.Statistics');
        TypeNames.Add('Inventory.AssemblyToOrder.Get');
        TypeNames.Add('Inventory.AssemblyBOM.Get');
        TypeNames.Add('Inventory.AvailabilityByPeriod.Get');
        TypeNames.Add('Inventory.AvailableToPromise.Get');
        TypeNames.Add('Inventory.AgedInventory.Get');
        TypeNames.Add('Inventory.AvailabilityByEvent.Get');
        TypeNames.Add('Inventory.Attribute.Create');
        TypeNames.Add('Inventory.Attribute.Get');
        TypeNames.Add('Inventory.Attribute.Update');
        TypeNames.Add('Inventory.AttributeDefinition.Create');
        TypeNames.Add('Inventory.Cost.Get');
        TypeNames.Add('Inventory.CostToGL.Test');
        TypeNames.Add('Inventory.Item.Create');
        TypeNames.Add('Inventory.ItemApplication.Get');
        TypeNames.Add('Inventory.ItemApplication.Reapply');
        TypeNames.Add('Inventory.ItemApplication.Unapply');
        TypeNames.Add('Inventory.ItemCategory.Get');
        TypeNames.Add('Inventory.ItemCategory.Set');
        TypeNames.Add('Inventory.ItemCharge.Assign');
        TypeNames.Add('Inventory.ItemCharge.Get');
        TypeNames.Add('Inventory.ItemReference.Resolve');
        TypeNames.Add('Inventory.OrderTracking.Get');
        TypeNames.Add('Inventory.SKU.Create');
        TypeNames.Add('Inventory.SKU.Get');
        TypeNames.Add('Inventory.Period.Get');
        TypeNames.Add('Inventory.PhysInventory.Calculate');
        TypeNames.Add('Inventory.PhysInventory.Post');
        TypeNames.Add('Inventory.PhysInventory.Record');
        TypeNames.Add('Inventory.Price.Update');
        TypeNames.Add('Inventory.Reclassification.Check');
        TypeNames.Add('Inventory.Reclassification.PreviewPost');
        TypeNames.Add('Inventory.Reservation.AutoReserve');
        TypeNames.Add('Inventory.Reservation.Cancel');
        TypeNames.Add('Inventory.Reservation.Create');
        TypeNames.Add('Inventory.Reservation.Get');
        TypeNames.Add('Inventory.Revaluation.Calculate');
        TypeNames.Add('Inventory.TrackingAvailability.Get');
        TypeNames.Add('Inventory.Transfer.UndoReceipt');
        TypeNames.Add('Inventory.TransferOrder.Create');
        TypeNames.Add('Inventory.TransferOrder.Post');
        TypeNames.Add('Inventory.TransferOrder.PreviewPost');
        TypeNames.Add('Inventory.TransferOrder.Release');
        TypeNames.Add('Inventory.TransferOrder.Reopen');
        TypeNames.Add('Inventory.TransferOrder.Statistics');
        LibraryAssert.AreEqual(51, TypeNames.Count(), 'The scoped catalogue census must stay complete.');
        foreach TypeName in TypeNames do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            MessageImpl := MessageType;
            Discovery := MessageType;
            PreviousLanguage := GlobalLanguage();
            GlobalLanguage(1033);
            EnglishDescription := MessageImpl.GetDescription();
            EnglishKeywords := Discovery.GetKeywords();
            EnglishSelection := Discovery.GetSelectionDescription();
            GlobalLanguage(1039);
            IcelandicDescription := MessageImpl.GetDescription();
            IcelandicKeywords := Discovery.GetKeywords();
            IcelandicSelection := Discovery.GetSelectionDescription();
            GlobalLanguage(PreviousLanguage);
            LibraryAssert.IsFalse(EnglishDescription = '', TypeName + ' needs an English description.');
            LibraryAssert.IsFalse(EnglishKeywords = '', TypeName + ' needs English keywords.');
            LibraryAssert.IsFalse(EnglishSelection = '', TypeName + ' needs an English selection description.');
            LibraryAssert.IsFalse(IcelandicDescription = '', TypeName + ' needs an Icelandic description.');
            LibraryAssert.IsFalse(IcelandicKeywords = '', TypeName + ' needs Icelandic keywords.');
            LibraryAssert.IsFalse(IcelandicSelection = '', TypeName + ' needs an Icelandic selection description.');
            LibraryAssert.AreNotEqual(EnglishDescription, IcelandicDescription, TypeName + ' description must follow LCID 1039.');
            LibraryAssert.AreNotEqual(EnglishKeywords, IcelandicKeywords, TypeName + ' keywords must follow LCID 1039.');
            LibraryAssert.AreNotEqual(EnglishSelection, IcelandicSelection, TypeName + ' selection description must follow LCID 1039.');
        end;
    end;

    [Test]
    procedure RemainingCatalogue_UsesIcelandicAt1039()
    var
        MessageType: Enum "Message Type ori";
        MessageImpl: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        TypeNames: List of [Text];
        TypeName: Text;
        EnglishDescription: Text;
        EnglishKeywords: Text;
        EnglishSelection: Text;
        IcelandicDescription: Text;
        IcelandicKeywords: Text;
        IcelandicSelection: Text;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        TypeNames.Add('Inventory.AdjustCost.Run');
        TypeNames.Add('Inventory.CostToGL.Post');
        TypeNames.Add('Inventory.Period.Close');
        TypeNames.Add('Inventory.Period.Reopen');
        TypeNames.Add('Inventory.Tracking.Assign');
        TypeNames.Add('Inventory.Tracking.Delete');
        TypeNames.Add('Inventory.Transfer.UndoShipment');
        TypeNames.Add('Inventory.Assembly.UndoPost');
        TypeNames.Add('Inventory.Reclassification.Post');
        LibraryAssert.AreEqual(9, TypeNames.Count(), 'The remaining catalogue census must stay the nine types from issue 126.');
        foreach TypeName in TypeNames do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            MessageImpl := MessageType;
            Discovery := MessageType;
            PreviousLanguage := GlobalLanguage();
            GlobalLanguage(1033);
            EnglishDescription := MessageImpl.GetDescription();
            EnglishKeywords := Discovery.GetKeywords();
            EnglishSelection := Discovery.GetSelectionDescription();
            GlobalLanguage(1039);
            IcelandicDescription := MessageImpl.GetDescription();
            IcelandicKeywords := Discovery.GetKeywords();
            IcelandicSelection := Discovery.GetSelectionDescription();
            GlobalLanguage(PreviousLanguage);
            LibraryAssert.AreNotEqual(EnglishDescription, IcelandicDescription, TypeName + ' description must follow LCID 1039.');
            LibraryAssert.AreNotEqual(EnglishKeywords, IcelandicKeywords, TypeName + ' keywords must follow LCID 1039.');
            LibraryAssert.AreNotEqual(EnglishSelection, IcelandicSelection, TypeName + ' selection description must follow LCID 1039.');
        end;
    end;

    [Test]
    procedure PublicHelp_ClearsDeveloperNotes()
    var
        ReservationImpl: Codeunit "Reservation Create Impl ori";
        CostToGLImpl: Codeunit "Cost To GL Test Impl ori";
        Notes: Text;
    begin
        InitializeLanguage();
        Notes := 'Previous message notes';
        // Reservation.Create publishes caller notes (#122); they replace previous output and carry no compiler instructions.
        LibraryAssert.IsTrue(ReservationImpl.GetNotes(Notes), 'Reservation.Create publishes its caller notes.');
        LibraryAssert.IsFalse(Notes.Contains('Previous message notes'), 'Reservation.Create must replace previous notes.');
        LibraryAssert.IsFalse(Notes.Contains('compiler'), 'Reservation.Create must not expose developer notes.');
        LibraryAssert.IsTrue(Notes.Contains('Inventory.Reservation.Cancel'), 'Reservation.Create notes name the cancel type.');
        Notes := 'Previous message notes';
        LibraryAssert.IsFalse(CostToGLImpl.GetNotes(Notes), 'CostToGL.Test must not expose developer notes.');
        LibraryAssert.AreEqual('', Notes, 'CostToGL.Test must clear previous notes.');
    end;

    [Test]
    procedure AllInventoryTypes_HaveRequiredContractChapters()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        TypeName: Text;
        Chapter: Text;
    begin
        InitializeLanguage();
        foreach TypeName in InventoryTypes() do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            LibraryAssert.IsTrue(ContractMgt.GetContract(MessageType, Contract), TypeName + ' must declare a contract.');
            foreach Chapter in RequiredChapters(TypeName) do
                LibraryAssert.IsTrue(Contract.Contains(Chapter), TypeName + ' must declare chapter ' + Chapter + '.');
        end;
    end;

    [Test]
    procedure AllInventoryTypes_HaveBilingualDiscovery()
    var
        MessageType: Enum "Message Type ori";
        Discovery: Interface "Msg Discovery ori";
        TypeName: Text;
    begin
        InitializeLanguage();
        foreach TypeName in InventoryTypes() do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            Discovery := MessageType;
            LibraryAssert.IsFalse(Discovery.GetKeywords() = '', TypeName + ' must have discovery keywords.');
            LibraryAssert.IsFalse(Discovery.GetSelectionDescription() = '', TypeName + ' must have a selection description.');
        end;
    end;

    /// <summary>Fails when an Inventory help contract names an empty or unknown related message type.</summary>
    [Test]
    procedure AllInventoryTypes_RelatedNamesExist()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        RelatedToken: JsonToken;
        EntryToken: JsonToken;
        RelatedEntries: JsonArray;
        NameToken: JsonToken;
        UseToken: JsonToken;
        Entry: JsonObject;
        Catalogue: List of [Text];
        Walked: List of [Text];
        ItemJournalNames: List of [Text];
        AppTypes: List of [Text];
        CostGetNames: List of [Text];
        TypeName: Text;
        AppType: Text;
        RelatedName: Text;
        EntryJson: Text;
        CheckedCount: Integer;
        SawCostGet: Boolean;
    begin
        InitializeLanguage();
        // [GIVEN] Every registered Inventory message type.
        // [WHEN] The help contract reader returns the related chapter.
        Catalogue := MessageType.Names();
        foreach TypeName in Catalogue do
            if TypeName.StartsWith('Inventory.') then begin
                Walked.Add(TypeName);
                if TypeName.StartsWith('Inventory.ItemJournal.') then
                    ItemJournalNames.Add(TypeName);
                MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
                Clear(Contract);
                LibraryAssert.IsTrue(ContractMgt.GetContract(MessageType, Contract), TypeName + ' must declare a help contract.');
                CheckedCount += 1;
                if TypeName = 'Inventory.Cost.Get' then
                    SawCostGet := true;
                if Contract.Get('related', RelatedToken) then begin
                    LibraryAssert.IsTrue(RelatedToken.IsArray(), TypeName + ' related chapter must be an array.');
                    RelatedEntries := RelatedToken.AsArray();
                    foreach EntryToken in RelatedEntries do begin
                        EntryToken.WriteTo(EntryJson);
                        LibraryAssert.IsTrue(EntryToken.IsObject(), TypeName + ' related entry must be an object. ' + EntryJson);
                        Entry := EntryToken.AsObject();
                        LibraryAssert.IsTrue(Entry.Get('name', NameToken), TypeName + ' related entry must have a name. ' + EntryJson);
                        LibraryAssert.IsTrue(NameToken.IsValue(), TypeName + ' related name must be text. ' + EntryJson);
                        RelatedName := NameToken.AsValue().AsText();
                        LibraryAssert.AreNotEqual('', RelatedName, TypeName + ' related name must not be empty.');
                        LibraryAssert.IsTrue(Catalogue.Contains(RelatedName), TypeName + ' names related message type ' + RelatedName + ', which does not exist.');
                        LibraryAssert.IsTrue(Entry.Get('useInsteadWhen', UseToken), TypeName + ' related entry must say when to use ' + RelatedName + '.');
                        LibraryAssert.IsTrue(UseToken.IsValue(), TypeName + ' useInsteadWhen must be text.');
                        LibraryAssert.AreNotEqual('', UseToken.AsValue().AsText(), TypeName + ' useInsteadWhen must not be empty.');
                        if TypeName = 'Inventory.Cost.Get' then
                            CostGetNames.Add(RelatedName);
                    end;
                end;
            end;
        // [THEN] Foundation's item journal types are present, and the other walked names are this app's registered types.
        LibraryAssert.IsTrue(Walked.Contains('Inventory.ItemJournal.Check'), 'Inventory.ItemJournal.Check is registered.');
        LibraryAssert.IsTrue(Walked.Contains('Inventory.ItemJournal.Create'), 'Inventory.ItemJournal.Create is registered.');
        LibraryAssert.IsTrue(Walked.Contains('Inventory.ItemJournal.Post'), 'Inventory.ItemJournal.Post is registered.');
        LibraryAssert.IsTrue(Walked.Contains('Inventory.ItemJournal.PreviewPost'), 'Inventory.ItemJournal.PreviewPost is registered.');
        // Foundation owns the Inventory.ItemJournal.* types and may add more, so only the four above are required.
        LibraryAssert.IsTrue(ItemJournalNames.Count() >= 4, 'Foundation registers at least the four Inventory.ItemJournal types above.');
        LibraryAssert.AreEqual(87, CheckedCount - ItemJournalNames.Count(), 'This app registers 87 Inventory types.');
        AppTypes := AppRegisteredInventoryTypes();
        LibraryAssert.AreEqual(87, AppTypes.Count(), 'The registered Inventory type list for this app has 87 names.');
        foreach AppType in AppTypes do
            LibraryAssert.IsTrue(Walked.Contains(AppType), AppType + ' is registered in this app but was not walked.');
        foreach TypeName in Walked do
            if not TypeName.StartsWith('Inventory.ItemJournal.') then
                LibraryAssert.IsTrue(AppTypes.Contains(TypeName), TypeName + ' is not registered by this app.');
        LibraryAssert.IsTrue(SawCostGet, 'Inventory.Cost.Get is a registered message type.');
        LibraryAssert.AreEqual(2, CostGetNames.Count(), 'Inventory.Cost.Get names two related message types.');
        LibraryAssert.IsTrue(CostGetNames.Contains('Inventory.AdjustCost.Run'), 'Inventory.Cost.Get relates to Inventory.AdjustCost.Run.');
        LibraryAssert.IsTrue(CostGetNames.Contains('Inventory.Revaluation.Calculate'), 'Inventory.Cost.Get relates to Inventory.Revaluation.Calculate.');
    end;

    /// <summary>An empty physical inventory batch is PreconditionFailed on the contract and at runtime.</summary>
    [Test]
    procedure PhysInventoryPost_EmptyBatch_ReturnsPreconditionFailed()
    var
        ItemJournalTemplate: Record "Item Journal Template";
        ItemJournalBatch: Record "Item Journal Batch";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Helper: Codeunit "Transfer Order Test Helper";
        LibraryInventory: Codeunit "Library - Inventory";
        Contract: JsonObject;
        ErrorEntry: JsonObject;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        InitializeLanguage();
        DomainSetup.EnablePhysicalInventory();
        // [GIVEN] The help contract names PreconditionFailed for an empty batch.
        LibraryAssert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Inventory.PhysInventory.Post", Contract), 'Inventory.PhysInventory.Post must declare a contract.');
        GetNamedMember(Contract, 'errors', 'code', 'PreconditionFailed', ErrorEntry);
        // [WHEN] The registered post type runs against a physical inventory batch with no lines.
        LibraryInventory.SelectItemJournalTemplateName(ItemJournalTemplate, ItemJournalTemplate.Type::"Phys. Inventory");
        LibraryInventory.SelectItemJournalBatchName(ItemJournalBatch, ItemJournalTemplate.Type::"Phys. Inventory", ItemJournalTemplate.Name);
        LibraryInventory.ClearItemJournal(ItemJournalTemplate, ItemJournalBatch);
        RequestJson.Add('journalTemplateName', ItemJournalTemplate.Name);
        RequestJson.Add('journalBatchName', ItemJournalBatch.Name);
        GlobalLanguage(1033);
        Helper.ProcessMessage("Message Type ori"::"Inventory.PhysInventory.Post", RequestJson, ResponseJson);
        GlobalLanguage(SessionLanguageId);
        // [THEN] The response carries PreconditionFailed for journalBatchName.
        LibraryAssert.IsTrue(ResponseJson.Get('status', Token), 'status missing');
        LibraryAssert.AreEqual('Error', Token.AsValue().AsText(), 'An empty batch is not posted.');
        LibraryAssert.IsTrue(ResponseJson.Get('code', Token), 'code missing');
        LibraryAssert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Empty batch code.');
        LibraryAssert.IsTrue(ResponseJson.Get('parameter', Token), 'parameter missing');
        LibraryAssert.AreEqual('journalBatchName', Token.AsValue().AsText(), 'parameter');
        LibraryAssert.IsTrue(ResponseJson.Get('received', Token), 'received missing');
        LibraryAssert.AreEqual(ItemJournalBatch.Name, Token.AsValue().AsText(), 'received is the batch name');
        LibraryAssert.IsTrue(ResponseJson.Get('expected', Token), 'expected missing');
        LibraryAssert.AreEqual('at least one journal line', Token.AsValue().AsText(), 'expected names a non-empty batch');
        LibraryAssert.IsTrue(ResponseJson.Get('nextStep', Token), 'nextStep missing');
        LibraryAssert.AreNotEqual('', Token.AsValue().AsText(), 'nextStep');
    end;

    [Test]
    procedure InventoryEffects_MatchOperation()
    begin
        InitializeLanguage();
        AssertEffect('Inventory.Attribute.Get', 'read');
        AssertEffect('Inventory.Attribute.Create', 'write');
        AssertEffect('Inventory.Attribute.Update', 'write');
        AssertEffect('Inventory.AttributeDefinition.Create', 'write');
        AssertEffect('Inventory.TransferOrder.Create', 'write');
        AssertEffect('Inventory.TransferOrder.Release', 'write');
        AssertEffect('Inventory.TransferOrder.Reopen', 'write');
        AssertEffect('Inventory.TransferOrder.Post', 'irreversible');
        AssertEffect('Inventory.TransferOrder.PreviewPost', 'read');
        AssertEffect('Inventory.TransferOrder.Statistics', 'read');
        AssertEffect('Inventory.AssemblyOrder.Create', 'write');
        AssertEffect('Inventory.AssemblyOrder.RefreshLines', 'write');
        AssertEffect('Inventory.AssemblyOrder.Release', 'write');
        AssertEffect('Inventory.AssemblyOrder.Reopen', 'write');
        AssertEffect('Inventory.AssemblyOrder.Post', 'irreversible');
        AssertEffect('Inventory.AssemblyOrder.PreviewPost', 'read');
        AssertEffect('Inventory.AssemblyOrder.Statistics', 'read');
        AssertEffect('Inventory.ItemTracing.Get', 'read');
        AssertEffect('Inventory.AssemblyToOrder.Get', 'read');
        AssertEffect('Inventory.AssemblyBOM.Get', 'read');
    end;

    local procedure AssertEffect(TypeName: Text; Expected: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Effect: JsonObject;
        EffectToken: JsonToken;
    begin
        MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
        ContractMgt.GetContract(MessageType, Contract);
        Contract.Get('effect', EffectToken);
        Effect := EffectToken.AsObject();
        Effect.Get('effect', EffectToken);
        LibraryAssert.AreEqual(Expected, EffectToken.AsValue().AsText(), TypeName + ' effect mismatch.');
    end;

    local procedure InventoryTypes() Types: List of [Text]
    begin
        Types.Add('Inventory.Attribute.Get');
        Types.Add('Inventory.Attribute.Create');
        Types.Add('Inventory.Attribute.Update');
        Types.Add('Inventory.AttributeDefinition.Create');
        Types.Add('Inventory.TransferOrder.Create');
        Types.Add('Inventory.TransferOrder.Release');
        Types.Add('Inventory.TransferOrder.Reopen');
        Types.Add('Inventory.TransferOrder.Post');
        Types.Add('Inventory.TransferOrder.PreviewPost');
        Types.Add('Inventory.TransferOrder.Statistics');
        Types.Add('Inventory.AssemblyOrder.Create');
        Types.Add('Inventory.AssemblyOrder.RefreshLines');
        Types.Add('Inventory.AssemblyOrder.Release');
        Types.Add('Inventory.AssemblyOrder.Reopen');
        Types.Add('Inventory.AssemblyOrder.Post');
        Types.Add('Inventory.AssemblyOrder.PreviewPost');
        Types.Add('Inventory.AssemblyOrder.Statistics');
    end;

    local procedure AppRegisteredInventoryTypes() Types: List of [Text]
    begin
        Types.Add('Inventory.PhysInventoryOrder.Create');
        Types.Add('Inventory.PhysInventoryOrder.Finish');
        Types.Add('Inventory.PhysInventoryOrder.Post');

        Types.Add('Inventory.ItemSubstitution.Get');
        Types.Add('Inventory.Cost.Update');
        Types.Add('Inventory.StandardCost.Suggest');
        Types.Add('Inventory.StandardCost.Implement');
        Types.Add('Inventory.Revaluation.Post');
        Types.Add('Inventory.Revaluation.PreviewPost');
        Types.Add('Inventory.Tracking.Get');
        Types.Add('Inventory.PhysInventory.Check');
        Types.Add('Inventory.PhysInventory.PreviewPost');
        Types.Add('Inventory.PhysInventory.RecordCount');

        Types.Add('Inventory.Attribute.Get');
        Types.Add('Inventory.Attribute.Create');
        Types.Add('Inventory.Attribute.Update');
        Types.Add('Inventory.AttributeDefinition.Create');
        Types.Add('Inventory.AvailabilityByPeriod.Get');
        Types.Add('Inventory.AgedInventory.Get');
        Types.Add('Inventory.AvailabilityByEvent.Get');
        Types.Add('Inventory.TransferOrder.Create');
        Types.Add('Inventory.TransferOrder.Release');
        Types.Add('Inventory.TransferOrder.Reopen');
        Types.Add('Inventory.TransferOrder.Post');
        Types.Add('Inventory.TransferOrder.Ship');
        Types.Add('Inventory.TransferOrder.Receive');
        Types.Add('Inventory.TransferOrder.PreviewPost');
        Types.Add('Inventory.TransferOrder.Statistics');
        Types.Add('Inventory.AssemblyOrder.Create');
        Types.Add('Inventory.AssemblyOrder.RefreshLines');
        Types.Add('Inventory.AssemblyOrder.Release');
        Types.Add('Inventory.AssemblyOrder.Reopen');
        Types.Add('Inventory.AssemblyOrder.Post');
        Types.Add('Inventory.AssemblyOrder.PreviewPost');
        Types.Add('Inventory.AssemblyOrder.Statistics');
        Types.Add('Inventory.AdjustCost.Run');
        Types.Add('Inventory.Cost.Get');
        Types.Add('Inventory.Valuation.Get');
        Types.Add('Inventory.CostToGL.Post');
        Types.Add('Inventory.CostToGL.Test');
        Types.Add('Inventory.Tracking.Assign');
        Types.Add('Inventory.Tracking.Delete');
        Types.Add('Inventory.TrackingAvailability.Get');
        Types.Add('Inventory.TrackingInfo.Get');
        Types.Add('Inventory.Transfer.UndoShipment');
        Types.Add('Inventory.Transfer.UndoReceipt');
        Types.Add('Inventory.Assembly.UndoPost');
        Types.Add('Inventory.ItemApplication.Get');
        Types.Add('Inventory.ItemApplication.Unapply');
        Types.Add('Inventory.ItemApplication.Reapply');
        Types.Add('Inventory.Reclassification.Check');
        Types.Add('Inventory.Reclassification.PreviewPost');
        Types.Add('Inventory.Reclassification.Post');
        Types.Add('Inventory.Period.Get');
        Types.Add('Inventory.Period.Close');
        Types.Add('Inventory.Period.Reopen');
        Types.Add('Inventory.Price.Update');
        Types.Add('Inventory.Revaluation.Calculate');
        Types.Add('Inventory.Reservation.Get');
        Types.Add('Inventory.Reservation.Create');
        Types.Add('Inventory.Reservation.Cancel');
        Types.Add('Inventory.PhysInventory.Calculate');
        Types.Add('Inventory.CycleCount.Calculate');
        Types.Add('Inventory.PhysInventory.Record');
        Types.Add('Inventory.PhysInventory.Post');
        Types.Add('Inventory.ItemReference.Resolve');
        Types.Add('Inventory.ItemReference.Set');
        Types.Add('Inventory.ItemCharge.Assign');
        Types.Add('Inventory.ItemCharge.Get');
        Types.Add('Inventory.ItemCategory.Get');
        Types.Add('Inventory.ItemCategory.Set');
        Types.Add('Inventory.ItemVariant.Get');
        Types.Add('Inventory.ItemVariant.Create');
        Types.Add('Inventory.Item.Create');
        Types.Add('Inventory.NonstockItem.Create');
        Types.Add('Inventory.ItemUnitOfMeasure.Get');
        Types.Add('Inventory.ItemUnitOfMeasure.Create');
        Types.Add('Inventory.Reservation.AutoReserve');
        Types.Add('Inventory.OrderTracking.Get');
        Types.Add('Inventory.ItemTracing.Get');
        Types.Add('Inventory.AvailableToPromise.Get');
        Types.Add('Inventory.PlanningWorksheet.Calculate');
        Types.Add('Inventory.PlanningWorksheet.CarryOut');
        Types.Add('Inventory.AssemblyToOrder.Get');
        Types.Add('Inventory.AssemblyBOM.Get');
        Types.Add('Inventory.SKU.Create');
        Types.Add('Inventory.SKU.Get');
    end;

    local procedure RequiredChapters(TypeName: Text) Chapters: List of [Text]
    begin
        Chapters.Add('envelope');
        Chapters.Add('response');
        Chapters.Add('errors');
        Chapters.Add('effect');
        Chapters.Add('metering');
        Chapters.Add('related');
        if not (TypeName in ['Inventory.AttributeDefinition.Create', 'Inventory.AssemblyOrder.Create', 'Inventory.TransferOrder.Create']) then
            Chapters.Add('target');
        if TypeName in ['Inventory.Attribute.Get', 'Inventory.Attribute.Create', 'Inventory.Attribute.Update', 'Inventory.AttributeDefinition.Create', 'Inventory.TransferOrder.Create', 'Inventory.TransferOrder.Release', 'Inventory.TransferOrder.Reopen', 'Inventory.TransferOrder.Statistics', 'Inventory.TransferOrder.Post', 'Inventory.TransferOrder.PreviewPost', 'Inventory.AssemblyOrder.Create', 'Inventory.AssemblyOrder.RefreshLines', 'Inventory.AssemblyOrder.Release', 'Inventory.AssemblyOrder.Reopen', 'Inventory.AssemblyOrder.Statistics', 'Inventory.AssemblyOrder.Post', 'Inventory.AssemblyOrder.PreviewPost', 'Inventory.AssemblyToOrder.Get', 'Inventory.AssemblyBOM.Get', 'Inventory.Item.Create', 'Inventory.AvailableToPromise.Get'] then
            Chapters.Add('parameters');
        if TypeName in ['Inventory.TransferOrder.Create', 'Inventory.TransferOrder.PreviewPost', 'Inventory.AssemblyOrder.Create', 'Inventory.AssemblyOrder.PreviewPost'] then
            Chapters.Add('workflow');
        if TypeName in ['Inventory.Attribute.Get', 'Inventory.AttributeDefinition.Create', 'Inventory.TransferOrder.Create', 'Inventory.AssemblyOrder.Create', 'Inventory.AssemblyToOrder.Get', 'Inventory.AssemblyBOM.Get', 'Inventory.Item.Create', 'Inventory.AvailableToPromise.Get'] then
            Chapters.Add('examples');
        Chapters.Add('overview');
    end;

    local procedure OrdinalOf(TypeName: Text): Integer
    var
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
    begin
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        LibraryAssert.IsTrue(Names.Contains(TypeName), 'Message catalogue does not register ' + TypeName + '.');
        exit(Ordinals.Get(Names.IndexOf(TypeName)));
    end;

    /// <summary>Resolves the real Get catalogue entry and checks its existing read chapters.</summary>
    [Test]
    procedure AttributeGet_RegisteredContract_DeclaresReadChapters()
    begin
        InitializeLanguage();
        AssertAttributeContract('Inventory.Attribute.Get', Enum::"Message Type ori"::"Inventory.Attribute.Get".AsInteger(),
            'itemNo:string:false,itemId:string:false,id:string:false,systemId:string:false,recordSystemId:string:false,tableView:string:false,includeUnassigned:boolean:false,attributeNames:array:false,attributeIds:array:false',
            'status:string,items:array', 'read', true, 6, 3, 3,
            'Reads attribute definitions and assigned values for one or more Items without changing Business Central data.', '');
    end;

    /// <summary>Resolves the real Create catalogue entry and checks required mapping inputs.</summary>
    [Test]
    procedure AttributeCreate_RegisteredContract_DeclaresWriteChapters()
    begin
        InitializeLanguage();
        AssertAttributeContract('Inventory.Attribute.Create', Enum::"Message Type ori"::"Inventory.Attribute.Create".AsInteger(),
            'itemNo:string:false,itemId:string:false,id:string:false,systemId:string:false,recordSystemId:string:false,tableView:string:false,attributes:array:true,allowBlocked:boolean:false', 'status:string,itemNo:string,results:array',
            'write', false, 11, 2, 1,
            'Assigns one or more attribute values to an Item. Existing equal mappings are idempotent; set attributes[].overwrite to true or use Inventory.Attribute.Update to change an existing value.',
            'Attribute values are typed according to the definition. Set createValueIfMissing on an attribute object when an Option value may need to be created. Blocked items require allowBlocked.');
    end;

    /// <summary>Resolves the real Update catalogue entry and preserves existing mapping errors.</summary>
    [Test]
    procedure AttributeUpdate_RegisteredContract_DeclaresWriteChapters()
    begin
        InitializeLanguage();
        AssertAttributeContract('Inventory.Attribute.Update', Enum::"Message Type ori"::"Inventory.Attribute.Update".AsInteger(),
            'itemNo:string:false,itemId:string:false,id:string:false,systemId:string:false,recordSystemId:string:false,tableView:string:false,attributes:array:true,allowBlocked:boolean:false', 'status:string,itemNo:string,results:array',
            'write', false, 11, 2, 1,
            'Changes existing Item attribute mappings and returns the resulting values. Use Inventory.Attribute.Create when a mapping does not exist.',
            'Update is intentionally limited to mappings that already exist. The operation is isolated through its write process.');
    end;

    /// <summary>Resolves the real Definition catalogue entry without an Item or document target.</summary>
    [Test]
    procedure AttributeDefinition_RegisteredContract_HasNoTarget()
    begin
        InitializeLanguage();
        AssertAttributeContract('Inventory.AttributeDefinition.Create', Enum::"Message Type ori"::"Inventory.AttributeDefinition.Create".AsInteger(),
            'name:string:true,type:string:true,unitOfMeasure:string:false,optionValues:array:false',
            'status:string,attributeId:integer,attributeName:string,type:string,createdValues:array',
            'write', false, 8, 2, 1,
            'Creates an Item Attribute definition and optional Option values independently of an Item.', '');
    end;

    local procedure AssertAttributeContract(TypeName: Text; ExpectedOrdinal: Integer; ParameterSpec: Text; ResponseSpec: Text; ExpectedEffect: Text; Idempotent: Boolean; ErrorCount: Integer; RelatedCount: Integer; ExampleCount: Integer; ExpectedOverview: Text; ExpectedNotes: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        ContractInterface: Interface "Msg Contract ori";
        Contract: JsonObject;
        Envelope: JsonObject;
        Response: JsonObject;
        Effect: JsonObject;
        Workflow: JsonObject;
        Metering: JsonObject;
        Parameters: JsonArray;
        Target: JsonArray;
        Errors: JsonArray;
        Related: JsonArray;
        Examples: JsonArray;
        Token: JsonToken;
        Overview: Text;
        Notes: Text;
    begin
        LibraryAssert.AreEqual(ExpectedOrdinal, OrdinalOf(TypeName), 'Exact registered Attribute ordinal.');
        MessageType := Enum::"Message Type ori".FromInteger(ExpectedOrdinal);
        ContractInterface := MessageType;
        LibraryAssert.IsTrue(ContractInterface.GetParameters(Parameters), 'Attribute parameters chapter is present.');
        AssertAttributeParameters(Parameters, ParameterSpec);
        LibraryAssert.IsTrue(ContractInterface.GetResponse(Response), 'Attribute response chapter is present.');
        AssertJsonText(Response, 'contentType', 'text/json');
        Response.Get('fields', Token);
        AssertAttributeFields(Token.AsArray(), ResponseSpec);
        LibraryAssert.IsTrue(ContractInterface.GetEffect(Effect), 'Attribute effect chapter is present.');
        AssertJsonText(Effect, 'effect', ExpectedEffect);
        Effect.Get('idempotent', Token);
        LibraryAssert.AreEqual(Idempotent, Token.AsValue().AsBoolean(), 'Exact idempotence declaration.');
        LibraryAssert.IsTrue(ContractInterface.GetEnvelope(Envelope), 'Attribute envelope chapter is present.');
        AssertAttributeTarget(ContractInterface, Envelope, TypeName, Target);
        LibraryAssert.IsTrue(ContractInterface.GetErrors(Errors), 'Existing error chapter is present.');
        LibraryAssert.AreEqual(ErrorCount, Errors.Count(), 'Exact existing error count.');
        AssertAttributeError(Errors, TypeName);
        LibraryAssert.IsTrue(ContractInterface.GetRelated(Related), 'Existing related chapter is present.');
        LibraryAssert.AreEqual(RelatedCount, Related.Count(), 'Exact existing related count.');
        // Related names are the registered Inventory.Attribute message types. Legacy selectors return the same chapter.
        LibraryAssert.AreEqual(ExampleCount > 0, ContractInterface.GetExamples(Examples), 'Exact example chapter presence.');
        LibraryAssert.AreEqual(ExampleCount, Examples.Count(), 'Exact existing example count.');
        GlobalLanguage(1033);
        LibraryAssert.IsTrue(ContractInterface.GetOverview(Overview), 'Overview is present.');
        LibraryAssert.AreEqual(ExpectedOverview, Overview, 'Exact existing overview.');
        LibraryAssert.AreEqual(ExpectedNotes <> '', ContractInterface.GetNotes(Notes), 'Exact notes chapter presence.');
        LibraryAssert.AreEqual(ExpectedNotes, Notes, 'Exact existing notes.');
        GlobalLanguage(SessionLanguageId);
        LibraryAssert.IsFalse(ContractInterface.GetWorkflow(Workflow), 'Attribute workflow is absent.');
        LibraryAssert.IsFalse(ContractInterface.GetMetering(Metering), 'Attribute app adds no metering chapter.');
        // The example titles are translated: read the contract and the legacy parts in the same language.
        GlobalLanguage(1033);
        LibraryAssert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Real contract reader resolves the catalogue interface.');
        LibraryAssert.IsFalse(Contract.Contains('workflow'), 'Reader must omit workflow.');
        LibraryAssert.AreEqual(ExpectedNotes <> '', Contract.Contains('notes'), 'Reader notes presence.');
        LibraryAssert.IsTrue(Contract.Contains('metering'), 'Foundation composes metering even without app additions.');
        AssertAttributeLegacyPayloads(TypeName, Contract);
        GlobalLanguage(SessionLanguageId);
    end;

    local procedure AssertAttributeParameters(Parameters: JsonArray; Spec: Text)
    var
        Specs: List of [Text];
        Parts: List of [Text];
        Entry: JsonObject;
        Token: JsonToken;
        Expected: Text;
        Index: Integer;
    begin
        Specs := Spec.Split(',');
        LibraryAssert.AreEqual(Specs.Count(), Parameters.Count(), 'Exact parameter count; other chapters cannot donate fields.');
        Index := 0;
        foreach Expected in Specs do begin
            Parts := Expected.Split(':');
            Parameters.Get(Index, Token);
            Entry := Token.AsObject();
            AssertJsonText(Entry, 'name', Parts.Get(1));
            AssertJsonText(Entry, 'type', Parts.Get(2));
            Entry.Get('required', Token);
            LibraryAssert.AreEqual(Parts.Get(3) = 'true', Token.AsValue().AsBoolean(), 'Exact required flag.');
            LibraryAssert.IsFalse(Entry.Contains('default'), 'Existing helper has no typed default field; preserve the schema.');
            if Parts.Get(1) in ['includeUnassigned', 'allowBlocked'] then begin
                Entry.Get('description', Token);
                LibraryAssert.IsTrue(Token.AsValue().AsText().Contains('Default false.'), 'Existing false default description is preserved.');
            end;
            Index += 1;
        end;
    end;

    local procedure AssertAttributeFields(Fields: JsonArray; Spec: Text)
    var
        Specs: List of [Text];
        Parts: List of [Text];
        Entry: JsonObject;
        Token: JsonToken;
        Expected: Text;
        Index: Integer;
    begin
        Specs := Spec.Split(',');
        LibraryAssert.AreEqual(Specs.Count(), Fields.Count(), 'Exact response field count.');
        Index := 0;
        foreach Expected in Specs do begin
            Parts := Expected.Split(':');
            Fields.Get(Index, Token);
            Entry := Token.AsObject();
            AssertJsonText(Entry, 'name', Parts.Get(1));
            AssertJsonText(Entry, 'type', Parts.Get(2));
            Index += 1;
        end;
    end;

    local procedure AssertAttributeTarget(ContractInterface: Interface "Msg Contract ori"; Envelope: JsonObject; TypeName: Text; var Target: JsonArray)
    var
        Subject: JsonObject;
        Entry: JsonObject;
        Token: JsonToken;
        Sources: List of [Text];
        Source: Text;
        Index: Integer;
    begin
        Envelope.Get('subject', Token);
        Subject := Token.AsObject();
        if TypeName = 'Inventory.AttributeDefinition.Create' then begin
            AssertJsonText(Subject, 'use', 'notUsed');
            Subject.Get('forms', Token);
            LibraryAssert.AreEqual(0, Token.AsArray().Count(), 'Definition has no subject forms.');
            LibraryAssert.IsFalse(ContractInterface.GetTarget(Target), 'Definition target is absent.');
            LibraryAssert.AreEqual(0, Target.Count(), 'Definition does not fall back to document identifiers.');
            exit;
        end;
        AssertJsonText(Subject, 'use', 'optional');
        LibraryAssert.IsTrue(ContractInterface.GetTarget(Target), 'Item target is present.');
        LibraryAssert.AreEqual(5, Target.Count(), 'Exact Item target count.');
        Sources.Add('subject');
        Sources.Add('subject');
        Sources.Add('data.itemNo');
        Sources.Add('data.itemId, data.id, data.systemId, data.recordSystemId');
        Sources.Add('data.tableView');
        Index := 0;
        foreach Source in Sources do begin
            Target.Get(Index, Token);
            Entry := Token.AsObject();
            AssertJsonText(Entry, 'source', Source);
            Entry.Get('description', Token);
            LibraryAssert.IsFalse(Token.AsValue().AsText().Contains('document header'), 'Item has no document fallback.');
            Index += 1;
        end;
    end;

    local procedure AssertAttributeError(Errors: JsonArray; TypeName: Text)
    var
        Token: JsonToken;
        Entry: JsonObject;
        Value: JsonToken;
        Serialized: Text;
    begin
        foreach Token in Errors do begin
            Entry := Token.AsObject();
            LibraryAssert.IsTrue(Entry.Get('code', Value), TypeName + ' requires a code on every error.');
            LibraryAssert.AreNotEqual('', Value.AsValue().AsText(), 'Error code is populated.');
            LibraryAssert.IsTrue(Entry.Get('fix', Value), TypeName + ' requires a fix on every error.');
            LibraryAssert.AreNotEqual('', Value.AsValue().AsText(), 'Fix is populated.');
            Entry.WriteTo(Serialized);
            LibraryAssert.IsFalse(Serialized.Contains('Item.Attribute.'), 'Help names only registered Inventory types.');
        end;
        if TypeName = 'Inventory.AttributeDefinition.Create' then begin
            Errors.Get(6, Token);
            AssertJsonText(Token.AsObject(), 'code', 'PreconditionFailed');
        end;
    end;

    local procedure AssertAttributeLegacyPayloads(TypeName: Text; Contract: JsonObject)
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        Legacy: Text;
    begin
        Legacy := 'Item.' + TypeName.Substring(11);
        AssertChapterJson(Contract, 'envelope', Parts.GetEnvelope(Legacy).AsToken());
        AssertChapterJson(Contract, 'parameters', Parts.GetParameters(Legacy).AsToken());
        AssertResponseChapter(Contract, Parts.GetResponse(Legacy));
        // Main compares the composed response before this branch strips the shared code field.
        AssertComposedAttributeResponse(TypeName, Contract, Parts.GetResponse(Legacy));
        AssertComposedResponse(TypeName, Contract, Parts.GetResponse(Legacy));
        AssertComposedErrors(TypeName, Contract, Parts.GetErrors(Legacy));
        AssertChapterJson(Contract, 'effect', Parts.GetEffect(Legacy).AsToken());
        AssertChapterJson(Contract, 'related', Parts.GetRelated(Legacy).AsToken());
        if TypeName <> 'Inventory.AttributeDefinition.Create' then
            AssertChapterJson(Contract, 'target', Parts.GetTarget(Legacy).AsToken())
        else
            LibraryAssert.IsFalse(Contract.Contains('target'), 'Reader omits the Definition target.');
        AssertChapterJson(Contract, 'examples', Parts.GetExamples(Legacy).AsToken());
    end;


    /// <summary>Foundation 28.0.13+ appends the conditional error "code" descriptor, and 28.0.20+ the optional "warnings" descriptor (core #1673), to published responses. Every app-owned field must still match exactly and in order.</summary>
    local procedure AssertResponseChapter(Contract: JsonObject; Expected: JsonObject)
    var
        Trimmed: JsonObject;
        Wrapper: JsonObject;
        ActualFields: JsonArray;
        OwnFields: JsonArray;
        Token: JsonToken;
        Field: JsonToken;
        Last: JsonToken;
        Index: Integer;
        FoundationCount: Integer;
    begin
        LibraryAssert.IsTrue(Contract.Get('response', Token), 'Missing chapter response.');
        Trimmed := Token.AsObject().Clone().AsObject();
        Trimmed.Get('fields', Token);
        ActualFields := Token.AsArray();
        foreach Field in ActualFields do
            if not IsFoundationEnvelopeField(Field) then
                OwnFields.Add(Field);
        FoundationCount := ActualFields.Count() - OwnFields.Count();
        LibraryAssert.IsTrue(FoundationCount <= 2, 'Foundation adds at most the code and warnings response fields.');
        for Index := ActualFields.Count() - FoundationCount to ActualFields.Count() - 1 do begin
            ActualFields.Get(Index, Last);
            LibraryAssert.IsTrue(IsFoundationEnvelopeField(Last), 'The Foundation envelope descriptors are the last response fields.');
        end;
        Trimmed.Replace('fields', OwnFields);
        Wrapper.Add('response', Trimmed);
        AssertChapterJson(Wrapper, 'response', Expected.AsToken());
    end;

    local procedure IsFoundationEnvelopeField(Field: JsonToken): Boolean
    var
        NameToken: JsonToken;
    begin
        exit(Field.AsObject().Get('name', NameToken) and (NameToken.AsValue().AsText() in ['code', 'warnings']));
    end;

    local procedure AssertComposedResponse(TypeName: Text; Contract: JsonObject; Expected: JsonObject)
    var
        Implementation: Interface "Msg Contract ori";
        RawResponse: JsonObject;
        RawContract: JsonObject;
        ActualContract: JsonObject;
        ActualResponse: JsonObject;
        Actual: JsonToken;
        Entry: JsonToken;
        Fields: JsonArray;
        Info: ModuleInfo;
        CodeCount: Integer;
    begin
        Implementation := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
        Implementation.GetResponse(RawResponse);
        RawContract.Add('response', RawResponse);
        AssertChapterJson(RawContract, 'response', Expected.AsToken());
        LibraryAssert.IsTrue(Contract.Get('response', Actual), 'Composed response exists.');
        ActualResponse := Actual.AsObject();
        ActualResponse.Get('fields', Actual);
        foreach Entry in Actual.AsArray() do begin
            Entry.AsObject().Get('name', Actual);
            if Actual.AsValue().AsText() = 'code' then begin
                CodeCount += 1;
                AssertJsonText(Entry.AsObject(), 'type', 'string');
                AssertJsonText(Entry.AsObject(), 'description', 'Present on errors only. The application error code, or BusinessCentralError when no code was supplied.');
            end else
                Fields.Add(Entry);
        end;
        NavApp.GetModuleInfo('7505e808-6e52-4b96-a328-82573391297a', Info);
        if Info.AppVersion >= Version.Create(28, 0, 13, 0) then
            LibraryAssert.AreEqual(1, CodeCount, 'Foundation 28.0.13 adds exactly one response code field.')
        else
            LibraryAssert.AreEqual(0, CodeCount, 'Earlier Foundation preserves response fields.');
        ActualResponse.Replace('fields', Fields);
        ActualContract.Add('response', ActualResponse);
        AssertChapterJson(ActualContract, 'response', Expected.AsToken());
    end;

    local procedure AssertComposedAttributeResponse(TypeName: Text; Contract: JsonObject; Expected: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Implementation: Interface "Msg Contract ori";
        Info: ModuleInfo;
        RawResponse: JsonObject;
        RawContract: JsonObject;
        Token: JsonToken;
        Fields: JsonArray;
    begin
        // The implementation must still match the legacy payload exactly.
        Implementation := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
        LibraryAssert.IsTrue(Implementation.GetResponse(RawResponse), 'Raw attribute response exists.');
        RawContract.Add('response', RawResponse);
        AssertChapterJson(RawContract, 'response', Expected.AsToken());
        // Foundation 28.0.13 adds its shared error code to composed JSON responses.
        LibraryAssert.IsTrue(NavApp.GetModuleInfo('7505e808-6e52-4b96-a328-82573391297a', Info), 'Foundation is installed.');
        if Info.AppVersion >= Version.Create(28, 0, 13, 0) then begin
            Expected.Get('fields', Token);
            Fields := Token.AsArray();
            Fields.Add(ContractMgt.ResponseField('code', 'string', 'Present on errors only. The application error code, or BusinessCentralError when no code was supplied.'));
            Expected.Replace('fields', Fields);
        end;
        AssertChapterJson(Contract, 'response', Expected.AsToken());
    end;


    local procedure AssertComposedErrors(TypeName: Text; Contract: JsonObject; Expected: JsonArray)
    var
        Implementation: Interface "Msg Contract ori";
        RawErrors: JsonArray;
        Actual: JsonToken;
        Entry: JsonToken;
        Code: JsonToken;
        Filtered: JsonArray;
        RawContract: JsonObject;
        ActualContract: JsonObject;
        RetryableCount: Integer;
        CodeText: Text;
    begin
        Implementation := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
        Implementation.GetErrors(RawErrors);
        RawContract.Add('errors', RawErrors);
        AssertChapterJson(RawContract, 'errors', Expected.AsToken());
        LibraryAssert.IsTrue(Contract.Get('errors', Actual), 'Composed errors chapter exists.');
        foreach Entry in Actual.AsArray() do begin
            CodeText := '';
            if Entry.AsObject().Get('code', Code) then
                CodeText := Code.AsValue().AsText();
            if CodeText = 'Retryable' then begin
                RetryableCount += 1;
                LibraryAssert.AreNotEqual('Inventory.Attribute.Get', TypeName, 'Read types do not acquire Retryable.');
                LibraryAssert.IsTrue(Entry.AsObject().Contains('when'), 'Retryable states its condition.');
                LibraryAssert.IsTrue(Entry.AsObject().Contains('fix'), 'Retryable states its recovery.');
            end else
                Filtered.Add(Entry);
        end;
        ActualContract.Add('errors', Filtered);
        AssertChapterJson(ActualContract, 'errors', Expected.AsToken());
        if (TypeName <> 'Inventory.Attribute.Get') and FoundationAppendsSharedRetryable() then
            LibraryAssert.AreEqual(1, RetryableCount, 'Foundation 28.0.11 appends exactly one shared Retryable entry.')
        else
            LibraryAssert.AreEqual(0, RetryableCount, 'This Foundation does not append a shared Retryable entry.');
    end;

    local procedure FoundationAppendsSharedRetryable(): Boolean
    var
        Info: ModuleInfo;
    begin
        // GetContract appends Retryable for a write effect from Foundation 28.0.11.
        // Release 28.0.10 has the enum and copies GetErrors unchanged. Release 28.0.3 has neither.
        if not NavApp.GetModuleInfo('7505e808-6e52-4b96-a328-82573391297a', Info) then
            Error('Bifrost Foundation is not installed.');
        exit(Info.AppVersion >= Version.Create(28, 0, 11, 0));
    end;

    local procedure AssertChapterJson(Contract: JsonObject; Chapter: Text; Expected: JsonToken)
    var
        Actual: JsonToken;
        ActualJson: Text;
        ExpectedJson: Text;
    begin
        LibraryAssert.IsTrue(Contract.Get(Chapter, Actual), 'Missing chapter ' + Chapter + '.');
        if Chapter = 'response' then
            StripFoundationResponseCode(Actual, Expected);
        Actual.WriteTo(ActualJson);
        Expected.WriteTo(ExpectedJson);
        LibraryAssert.AreEqual(ExpectedJson, ActualJson, 'Inventory and legacy Item helper chapter payloads match: ' + Chapter + '.');
    end;

    /// <summary>Checks the pre-report refusal codes advertised by AdjustCost help.</summary>
    [Test]
    procedure AdjustCostErrors_DescribePreReportValidation()
    var
        Implementation: Codeunit "Adjust Cost Run Impl ori";
        Errors: JsonArray;
        Entry: JsonToken;
        CodeToken: JsonToken;
        WhenToken: JsonToken;
        WhenText: Text;
        PreviousLanguage: Integer;
        LanguageId: Integer;
    begin
        InitializeLanguage();
        // PR #214 finding 4 | Time: none | Risk: metadata only.
        PreviousLanguage := GlobalLanguage();
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                GlobalLanguage(LanguageId);
                Implementation.GetErrors(Errors);
                foreach Entry in Errors do begin
                    Entry.AsObject().Get('code', CodeToken);
                    Entry.AsObject().Get('when', WhenToken);
                    WhenText := WhenToken.AsValue().AsText();
                    case CodeToken.AsValue().AsText() of
                        'InvalidParameterFormat':
                            LibraryAssert.AreEqual('A filter is not text or postToGL is not a JSON boolean.', WhenText, 'Only scalar format failures use InvalidParameterFormat.');
                        'InvalidParameter':
                            begin
                                LibraryAssert.IsTrue(LowerCase(WhenText).Contains('both filters are nonempty'), 'Both-filter refusal is InvalidParameter.');
                                LibraryAssert.IsFalse(LowerCase(WhenText).Contains('domain'), 'A turned-off domain never refuses execution (#267, #272).');
                                LibraryAssert.IsTrue(WhenText.Contains('filter is invalid'), 'Invalid-filter refusal is InvalidParameter.');
                                LibraryAssert.IsTrue(WhenText.Contains('before the report runs'), 'Selection validation precedes report execution.');
                            end;
                        'BusinessCentralError':
                            LibraryAssert.IsFalse(WhenText.Contains('for example when itemNoFilter'), 'Report errors must not claim the pre-report selection refusals.');
                    end;
                end;
            end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Both locales name the confirmation unit and the English help-only confirmation note.</summary>
    [Test]
    procedure CostingContracts_NameConfirmationUnitsInBothLocales()
    var
        Implementation: Interface "Msg Contract ori";
        MessageType: Enum "Message Type ori";
        Effect: JsonObject;
        Changes: JsonToken;
        Notes: Text;
        EnglishNotes: Text;
        PreviousLanguage: Integer;
        TypeName: Text;
        Types: List of [Text];
    begin
        InitializeLanguage();
        // PR #214 finding 5 | Time: none | Risk: metadata only.
        Types.Add('Inventory.AdjustCost.Run');
        Types.Add('Inventory.CostToGL.Post');
        PreviousLanguage := GlobalLanguage();
        foreach TypeName in Types do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            Implementation := MessageType;
            GlobalLanguage(1033);
            Implementation.GetNotes(EnglishNotes);
            LibraryAssert.IsTrue(EnglishNotes.Contains('expectedCount counts the one'), 'English help names a single run.');
            LibraryAssert.IsTrue(EnglishNotes.Contains('It does not bound the number of entries changed.'), 'Confirmation is not an entry limit.');
            LibraryAssert.IsTrue(EnglishNotes.Contains('with or without a subject'), 'Help says these runs are confirmed without a subject too.');
            LibraryAssert.IsTrue(EnglishNotes.Contains('The confirmation text does not show the subject.'), 'Help describes the confirmation text.');
            Implementation.GetEffect(Effect);
            Effect.Get('changes', Changes);
            LibraryAssert.IsTrue(Changes.AsValue().AsText().Contains('expectedCount counts the one'), 'Effect names the count unit.');
            GlobalLanguage(1039);
            Implementation.GetNotes(Notes);
            LibraryAssert.IsTrue(Notes.Contains('with or without a subject'), 'The count note is help-only English in every language (Gunnar 16.10.2026).');
            LibraryAssert.IsTrue(Notes.Contains('expectedCount'), 'Icelandic help names the confirmation key.');
            LibraryAssert.IsTrue(Notes.Contains('(1)'), 'Icelandic help gives the one-run count.');
            Implementation.GetEffect(Effect);
            Effect.Get('changes', Changes);
            LibraryAssert.IsTrue(Changes.AsValue().AsText().Contains('expectedCount'), 'Icelandic effect names the count unit.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Foundation 28.0.13 adds a response field named code. The legacy helper does not declare it.</summary>
    local procedure StripFoundationResponseCode(var Actual: JsonToken; Expected: JsonToken)
    var
        ActualFields: JsonArray;
        ExpectedFields: JsonArray;
        Filtered: JsonArray;
        ActualObject: JsonObject;
        ExpectedObject: JsonObject;
        Entry: JsonToken;
        FieldsToken: JsonToken;
        NameToken: JsonToken;
    begin
        if not (Actual.IsObject() and Expected.IsObject()) then
            exit;
        ActualObject := Actual.AsObject();
        ExpectedObject := Expected.AsObject();
        if not (ActualObject.Get('fields', FieldsToken) and FieldsToken.IsArray()) then
            exit;
        // Foundation 28.0.20 (core #1673) declares the optional warnings descriptor on every response; the app contracts do not own it.
        foreach Entry in FieldsToken.AsArray() do
            if Entry.IsObject() and Entry.AsObject().Get('name', NameToken) and (NameToken.AsValue().AsText() = 'warnings') then
                continue
            else
                Filtered.Add(Entry);
        ActualObject.Replace('fields', Filtered);
        Clear(Filtered);
        ActualObject.Get('fields', FieldsToken);
        Actual := ActualObject.AsToken();
        ActualFields := FieldsToken.AsArray();
        if ExpectedObject.Get('fields', FieldsToken) and FieldsToken.IsArray() then
            ExpectedFields := FieldsToken.AsArray();
        foreach Entry in ExpectedFields do
            if Entry.IsObject() then
                if Entry.AsObject().Get('name', NameToken) then
                    if NameToken.AsValue().AsText() = 'code' then
                        exit;
        foreach Entry in ActualFields do
            if Entry.IsObject() then begin
                if Entry.AsObject().Get('name', NameToken) then
                    if NameToken.AsValue().AsText() = 'code' then
                        continue;
                Filtered.Add(Entry);
            end else
                Filtered.Add(Entry);
        ActualObject.Replace('fields', Filtered);
        Actual := ActualObject.AsToken();
    end;

    /// <summary>Checks published costing parameter defaults through the contract reader.</summary>
    [Test]
    procedure CostingContracts_DeclareTypedDefaults()
    var
        Contract: JsonObject;
    begin
        InitializeLanguage();
        // PR #90 costing regression | Time: no Today/WorkDate dependency | Risk: metadata only; runtime tested separately.
        // Metadata only: this test makes no permission or report execution claim.
        LoadCostingContract('Inventory.AdjustCost.Run', Contract);
        AssertStringDefault(Contract, 'itemNoFilter');
        AssertStringDefault(Contract, 'itemCategoryFilter');
        AssertBooleanDefault(Contract, 'postToGL', false);
        LoadCostingContract('Inventory.CostToGL.Post', Contract);
        AssertStringDefault(Contract, 'itemNoFilter');
        AssertStringDefault(Contract, 'postingDateFilter');
    end;

    /// <summary>Checks the report 795 filter constraint and array-shaped preconditions.</summary>
    [Test]
    procedure CostingContracts_DeclareFilterPrecondition()
    var
        Contract: JsonObject;
        ChapterToken: JsonToken;
        Effect: JsonObject;
        Preconditions: JsonArray;
    begin
        InitializeLanguage();
        // PR #90 costing regression | Time: no Today/WorkDate dependency | Risk: metadata only; runtime tested separately.
        LoadCostingContract('Inventory.AdjustCost.Run', Contract);
        Contract.Get('effect', ChapterToken);
        Effect := ChapterToken.AsObject();
        Effect.Get('preconditions', ChapterToken);
        LibraryAssert.IsTrue(ChapterToken.IsArray(), 'Preconditions must be an array, not prose.');
        Preconditions := ChapterToken.AsArray();
        LibraryAssert.AreEqual(3, Preconditions.Count(), 'Keep the domain, report and conflicting-filter preconditions.');
        Preconditions.Get(2, ChapterToken);
        LibraryAssert.AreEqual('Only one of itemNoFilter and itemCategoryFilter may be nonempty; the cost adjustment rejects both. Each filter is at most 250 characters.', ChapterToken.AsValue().AsText(), 'Report 795 rejects simultaneous effective filters.');
        LoadCostingContract('Inventory.CostToGL.Post', Contract);
        Contract.Get('effect', ChapterToken);
        Effect := ChapterToken.AsObject();
        Effect.Get('preconditions', ChapterToken);
        LibraryAssert.IsTrue(ChapterToken.IsArray(), 'CostToGL preconditions must also be an array.');
    end;

    /// <summary>Checks normal-dispatch error mapping without claiming runtime execution.</summary>
    [Test]
    procedure CostingContracts_DeclareDispatcherFailure()
    var
        Contract: JsonObject;
        Error: JsonObject;
        ValueToken: JsonToken;
        ErrorToken: JsonToken;
        Errors: JsonArray;
        DispatcherDistinctionFound: Boolean;
    begin
        InitializeLanguage();
        // PR #90 costing regression | Time: no Today/WorkDate dependency | Risk: metadata only; runtime tested separately.
        LoadCostingContract('Inventory.AdjustCost.Run', Contract);
        GetNamedMember(Contract, 'errors', 'code', 'BusinessCentralError', Error);
        Error.Get('when', ValueToken);
        LibraryAssert.IsTrue(ValueToken.AsValue().AsText().Contains('after request formats and filter selection have passed validation'), 'Native report failures are distinguished from preflight format errors.');
        LibraryAssert.IsTrue(ValueToken.AsValue().AsText().Contains('returned with code BusinessCentralError'), 'Caught report errors have an explicit response code.');
        GetNamedMember(Contract, 'errors', 'code', 'InvalidParameterFormat', Error);
        Error.Get('when', ValueToken);
        LibraryAssert.IsTrue(ValueToken.AsValue().AsText().Contains('postToGL'), 'The Boolean format refusal is explicitly documented.');
        GetNamedMember(Contract, 'errors', 'code', 'MultipleErrors', Error);
        Contract.Get('errors', ValueToken);
        Errors := ValueToken.AsArray();
        foreach ErrorToken in Errors do begin
            Error := ErrorToken.AsObject();
            Error.Get('code', ValueToken);
            if ValueToken.AsValue().AsText() = 'BusinessCentralError' then begin
                Error.Get('when', ValueToken);
                DispatcherDistinctionFound := DispatcherDistinctionFound or (ValueToken.AsValue().AsText().Contains('normal Foundation scheduled-task error-handler path') and
                    ValueToken.AsValue().AsText().Contains('Synchronous dispatcher execution does not itself invoke that scheduled failure handler'));
            end;
        end;
        LibraryAssert.IsTrue(DispatcherDistinctionFound, 'A coded error must retain the distinction between direct invocation and dispatcher responses.');
        LoadCostingContract('Inventory.CostToGL.Post', Contract);
        GetNamedMember(Contract, 'errors', 'code', 'BusinessCentralError', Error);
        Error.Get('when', ValueToken);
        LibraryAssert.AreEqual('Native posting or selection fails.', ValueToken.AsValue().AsText(), 'Native posting failures retain the BusinessCentralError code.');
    end;

    /// <summary>Checks that CostToGL completion does not promise G/L posting.</summary>
    [Test]
    procedure CostingContracts_DiscloseReportOptions()
    var
        Contract: JsonObject;
        ChapterToken: JsonToken;
        Effect: JsonObject;
    begin
        InitializeLanguage();
        // PR #90 costing regression | Time: no Today/WorkDate dependency | Risk: metadata only; runtime tested separately.
        GlobalLanguage(1033);
        LoadCostingContract('Inventory.CostToGL.Post', Contract);
        Contract.Get('effect', ChapterToken);
        Effect := ChapterToken.AsObject();
        Effect.Get('changes', ChapterToken);
        AssertCostingEffectChanges(ChapterToken.AsValue().AsText());
        GlobalLanguage(SessionLanguageId);
        Effect.Get('idempotent', ChapterToken);
        LibraryAssert.IsFalse(ChapterToken.AsValue().AsBoolean(), 'No safe retry or idempotence guarantee is established.');
    end;

    local procedure AssertCostingEffectChanges(ComposedChanges: Text)
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        Implementation: Interface "Msg Contract ori";
        RawEffect: JsonObject;
        RawChanges: JsonToken;
        Expected: Text;
    begin
        Expected := 'Posts matching pending value entries to G/L with native per-entry posting. Both filters are applied. Commits the caller transaction before an isolated posting run; Omit Commit does not suppress this posting boundary. postedValueEntryCount and remainingValueEntryCount report the actual selected queue outcome. Omitting expectedCount returns a confirmation preview only when the company setting Require Irreversible Confirm is enabled, with or without a subject. When confirmation is not required, omitting expectedCount runs the operation immediately after normal validation and permission checks. expectedCount counts the one posting run (1), not the items or value entries selected by the filters. It does not bound the number of entries changed. The confirmation text does not show the subject. It names how many pending value entries the filters select (all pending value entries when no filter is sent; the number is left out without read permission on them) and each filter sent. A filter that is not a JSON string or is not a valid filter is refused before confirmation, and nothing is posted. A journalTemplateName or journalBatchName sent while General Ledger Setup does not require a journal template is not used: the posting runs and the Success answer names each one in warnings.';
        Implementation := "Message Type ori"::"Inventory.CostToGL.Post";
        Implementation.GetEffect(RawEffect);
        RawEffect.Get('changes', RawChanges);
        if Parts.SupportsConfirmation() then
            LibraryAssert.AreEqual(Expected + ' ' + Parts.CountUnitCostToGL() + ' ' + Parts.CountReadText(), RawChanges.AsValue().AsText(), 'Exact application posting contract with the count unit (#192).')
        else
            LibraryAssert.AreEqual(Expected, RawChanges.AsValue().AsText(), 'Exact application posting contract.');
        LibraryAssert.IsTrue(ComposedChanges.StartsWith(Expected), 'Composition preserves the entire application contract.');
        if Enum::"Bifrost Error Code ori".Names().Contains('ConfirmationRequired') then
            LibraryAssert.IsTrue(ComposedChanges.Substring(StrLen(Expected) + 1).Contains('expectedCount'), 'Foundation appends its confirmation rule.')
        else
            LibraryAssert.AreEqual(Expected, ComposedChanges, 'Legacy Foundation does not enrich the effect.');
    end;

    /// <summary>Checks omitted chapters clear reused interface outputs.</summary>
    [Test]
    procedure CostingContracts_ClearReusedChapters()
    var
        MessageType: Enum "Message Type ori";
        Implementation: Interface "Msg Contract ori";
        TypeName: Text;
        Types: List of [Text];
        ChapterKeys: List of [Text];
        ObjectChapter: JsonObject;
        ArrayChapter: JsonArray;
    begin
        InitializeLanguage();
        // PR #90 costing regression | Time: no Today/WorkDate dependency | Risk: metadata only; runtime tested separately.
        Types.Add('Inventory.AdjustCost.Run');
        Types.Add('Inventory.CostToGL.Post');
        foreach TypeName in Types do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            Implementation := MessageType;
            ObjectChapter.Add('stale', true);
            LibraryAssert.IsFalse(Implementation.GetWorkflow(ObjectChapter), 'No workflow is declared.');
            ChapterKeys := ObjectChapter.Keys();
            LibraryAssert.AreEqual(0, ChapterKeys.Count(), 'Absent workflow must clear old output.');
            ObjectChapter.Add('stale', true);
            LibraryAssert.IsFalse(Implementation.GetMetering(ObjectChapter), 'Foundation owns metering composition.');
            ChapterKeys := ObjectChapter.Keys();
            LibraryAssert.AreEqual(0, ChapterKeys.Count(), 'Absent app metering must clear old output.');
            ArrayChapter.Add('stale');
            LibraryAssert.IsTrue(Implementation.GetTarget(ArrayChapter), 'Unused subject has an explicit empty target.');
            LibraryAssert.AreEqual(0, ArrayChapter.Count(), 'Target must not retain previous records.');
        end;
    end;

    /// <summary>Exercises every costing chapter through the published enum interfaces.</summary>
    [Test]
    procedure CostingInterfaces_AllChapters_ReplaceReusedOutputs()
    var
        MessageType: Enum "Message Type ori";
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        Contract: Interface "Msg Contract ori";
        Types: List of [Text];
        TypeName: Text;
        TextChapter: Text;
        ObjectChapter: JsonObject;
        ErrorChapter: JsonObject;
        ArrayChapter: JsonArray;
        Keys: List of [Text];
        RepeatRead: Integer;
    begin
        InitializeLanguage();
        // PR #90 metadata-all-members | Time: no date dependency | Risk: metadata only.
        // [GIVEN] Both real mappings and outputs reused across repetitions and mappings.
        Types.Add('Inventory.AdjustCost.Run');
        Types.Add('Inventory.CostToGL.Post');
        foreach TypeName in Types do begin
            MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
            Implementation := MessageType;
            Discovery := MessageType;
            Contract := MessageType;
            LibraryAssert.AreEqual("Msg Direction ori"::Inbound, Implementation.GetMessageDirection(), 'Both operations are inbound.');
            LibraryAssert.AreEqual(27, Implementation.GetFilterTableNo(), 'Both filter tables are Item.');
            // The catalogue wording is checked in English; the chapters are read in the session language.
            GlobalLanguage(1033);
            AssertCostingCatalogue(TypeName, Implementation.GetDescription(), Discovery.GetSelectionDescription(), Discovery.GetKeywords());
            GlobalLanguage(SessionLanguageId);
            for RepeatRead := 1 to 2 do begin
                // [WHEN] Every chapter is read with deliberately stale output.
                ObjectChapter.Add('stale', true);
                LibraryAssert.IsTrue(Contract.GetEnvelope(ObjectChapter), 'Envelope is declared.');
                LibraryAssert.IsFalse(ObjectChapter.Contains('stale'), 'Envelope must replace output.');
                ArrayChapter.Add('stale');
                LibraryAssert.IsTrue(Contract.GetTarget(ArrayChapter), 'Target is explicitly empty.');
                LibraryAssert.AreEqual(0, ArrayChapter.Count(), 'No subject target.');
                ArrayChapter.Add('stale');
                LibraryAssert.IsTrue(Contract.GetParameters(ArrayChapter), 'Parameters are declared.');
                if TypeName = 'Inventory.AdjustCost.Run' then
                    LibraryAssert.AreEqual(3 + ConfirmationParameterCount(), ArrayChapter.Count(), 'Three supported request keys and expectedCount when Foundation has the protocol (#192).')
                else
                    LibraryAssert.AreEqual(4 + ConfirmationParameterCount(), ArrayChapter.Count(), 'Two applied filters, optional native journal template/batch and expectedCount when Foundation has the protocol (#192).');
                ArrayChapter.Add('stale');
                LibraryAssert.IsTrue(Contract.GetErrors(ArrayChapter), 'Errors are declared.');
                if TypeName = 'Inventory.AdjustCost.Run' then
                    LibraryAssert.AreEqual(7, ArrayChapter.Count(), 'Six adjustment error branches, including typed formats and collected errors, and the unknown key refusal (#384).')
                else begin
                    LibraryAssert.AreEqual(5, ArrayChapter.Count(), 'Two filter refusals (#339), posting permission, native posting/selection failures and the unknown key refusal (#384); a turned-off domain never refuses (#272).');
                    Clear(ObjectChapter);
                    ObjectChapter.Add('errors', ArrayChapter);
                    GetNamedMember(ObjectChapter, 'errors', 'code', 'PermissionDenied', ErrorChapter);
                    GetNamedMember(ObjectChapter, 'errors', 'code', 'BusinessCentralError', ErrorChapter);
                end;
                ObjectChapter.Add('stale', true);
                LibraryAssert.IsTrue(Contract.GetResponse(ObjectChapter), 'Response is declared.');
                LibraryAssert.IsFalse(ObjectChapter.Contains('stale'), 'Response must replace output.');
                AssertCostingResponseFields(TypeName, ObjectChapter);
                ObjectChapter.Add('stale', true);
                LibraryAssert.IsTrue(Contract.GetEffect(ObjectChapter), 'Effect is declared.');
                LibraryAssert.IsFalse(ObjectChapter.Contains('stale'), 'Effect must replace output.');
                ObjectChapter.Add('stale', true);
                LibraryAssert.IsFalse(Contract.GetMetering(ObjectChapter), 'Application adds no metering.');
                Keys := ObjectChapter.Keys();
                LibraryAssert.AreEqual(0, Keys.Count(), 'App metering clears output.');
                ArrayChapter.Add('stale');
                LibraryAssert.IsTrue(Contract.GetRelated(ArrayChapter), 'Related is declared.');
                LibraryAssert.AreEqual(1, ArrayChapter.Count(), 'One sibling operation.');
                ObjectChapter.Add('stale', true);
                LibraryAssert.IsFalse(Contract.GetWorkflow(ObjectChapter), 'Workflow omitted.');
                Keys := ObjectChapter.Keys();
                LibraryAssert.AreEqual(0, Keys.Count(), 'Workflow clears output.');
                ArrayChapter.Add('stale');
                LibraryAssert.IsTrue(Contract.GetExamples(ArrayChapter), 'Examples declared.');
                LibraryAssert.AreEqual(1, ArrayChapter.Count(), 'One example.');
                TextChapter := 'stale';
                LibraryAssert.IsTrue(Contract.GetOverview(TextChapter), 'Overview declared.');
                LibraryAssert.IsFalse((TextChapter = '') or (TextChapter = 'stale'), 'Overview replaces output.');
                TextChapter := 'stale';
                LibraryAssert.IsTrue(Contract.GetNotes(TextChapter), 'Notes declared.');
                LibraryAssert.IsFalse((TextChapter = '') or (TextChapter = 'stale'), 'Notes replace output.');
                // [THEN] Typed defaults are independently asserted by retained five tests.
            end;
        end;
    end;

    local procedure LoadCostingContract(TypeName: Text; var Contract: JsonObject)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
    begin
        Contract.Add('stale', true);
        MessageType := Enum::"Message Type ori".FromInteger(OrdinalOf(TypeName));
        LibraryAssert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'Costing implementation must declare its contract.');
        LibraryAssert.IsFalse(Contract.Contains('stale'), 'Contract reader must clear reused output.');
    end;

    local procedure AssertStringDefault(Contract: JsonObject; Name: Text)
    var
        Parameter: JsonObject;
        ValueToken: JsonToken;
        DefaultJson: Text;
    begin
        GetNamedMember(Contract, 'parameters', 'name', Name, Parameter);
        Parameter.Get('type', ValueToken);
        LibraryAssert.AreEqual('string', ValueToken.AsValue().AsText(), Name + ' type must be string.');
        Parameter.Get('default', ValueToken);
        ValueToken.WriteTo(DefaultJson);
        LibraryAssert.AreEqual('""', DefaultJson, Name + ' default must be a JSON string.');
        LibraryAssert.AreEqual('', ValueToken.AsValue().AsText(), Name + ' must declare its empty default.');
        Parameter.Get('required', ValueToken);
        LibraryAssert.IsFalse(ValueToken.AsValue().AsBoolean(), Name + ' is optional.');
    end;

    local procedure AssertBooleanDefault(Contract: JsonObject; Name: Text; Expected: Boolean)
    var
        Parameter: JsonObject;
        ValueToken: JsonToken;
        DefaultJson: Text;
    begin
        GetNamedMember(Contract, 'parameters', 'name', Name, Parameter);
        Parameter.Get('type', ValueToken);
        LibraryAssert.AreEqual('boolean', ValueToken.AsValue().AsText(), Name + ' type must be boolean.');
        Parameter.Get('default', ValueToken);
        ValueToken.WriteTo(DefaultJson);
        if Expected then
            LibraryAssert.AreEqual('true', DefaultJson, Name + ' default must be a JSON Boolean.')
        else
            LibraryAssert.AreEqual('false', DefaultJson, Name + ' default must be a JSON Boolean.');
        LibraryAssert.AreEqual(Expected, ValueToken.AsValue().AsBoolean(), Name + ' must declare a typed Boolean default.');
        Parameter.Get('required', ValueToken);
        LibraryAssert.IsFalse(ValueToken.AsValue().AsBoolean(), Name + ' is optional.');
    end;

    local procedure GetNamedMember(Contract: JsonObject; Chapter: Text; KeyName: Text; Expected: Text; var Member: JsonObject)
    var
        ChapterToken: JsonToken;
        EntryToken: JsonToken;
        ValueToken: JsonToken;
    begin
        Clear(Member);
        LibraryAssert.IsTrue(Contract.Get(Chapter, ChapterToken), 'Missing contract chapter ' + Chapter + '.');
        foreach EntryToken in ChapterToken.AsArray() do begin
            Member := EntryToken.AsObject();
            if Member.Get(KeyName, ValueToken) then
                if ValueToken.AsValue().AsText() = Expected then
                    exit;
        end;
        LibraryAssert.Fail('Missing ' + Chapter + ' entry ' + Expected + '.');
    end;

    local procedure AssertCostingCatalogue(TypeName: Text; Description: Text; Selection: Text; Keywords: Text)
    begin
        if TypeName = 'Inventory.AdjustCost.Run' then begin
            LibraryAssert.AreEqual('Adjusts item costs with an optional item or category filter and an explicit postToGL option.', Description, 'Exact AdjustCost description.');
            LibraryAssert.AreEqual('Run Adjust Cost - Item Entries for a filtered set of items, and optionally post the corrections to the general ledger.', Selection, 'Exact AdjustCost selection.');
            LibraryAssert.AreEqual('adjust cost,item entry correction,post to g/l,cost adjustment', Keywords, 'Exact AdjustCost keywords.');
        end else begin
            LibraryAssert.AreEqual('Posts selected pending inventory costs to G/L per entry and returns actual posted and remaining counts.', Description, 'Exact CostToGL description.');
            LibraryAssert.AreEqual('Post inventory value entries that are not yet posted to the general ledger.', Selection, 'Exact CostToGL selection.');
            LibraryAssert.AreEqual('post inventory cost,general ledger,cost posting', Keywords, 'Exact CostToGL keywords.');
        end;
    end;

    local procedure AssertCostingResponseFields(TypeName: Text; Response: JsonObject)
    var
        Field: JsonObject;
        Token: JsonToken;
    begin
        AssertJsonText(Response, 'contentType', 'text/json');
        Response.Get('fields', Token);
        if TypeName = 'Inventory.AdjustCost.Run' then
            LibraryAssert.AreEqual(6, Token.AsArray().Count(), 'Exact AdjustCost response field count.')
        else
            LibraryAssert.AreEqual(7, Token.AsArray().Count(), 'Exact CostToGL response field count, including warnings (#339).');
        GetNamedMember(Response, 'fields', 'name', 'status', Field);
        AssertJsonText(Field, 'type', 'string');
        GetNamedMember(Response, 'fields', 'name', 'itemNoFilter', Field);
        AssertJsonText(Field, 'type', 'string');
        if TypeName = 'Inventory.AdjustCost.Run' then begin
            GetNamedMember(Response, 'fields', 'name', 'itemCategoryFilter', Field);
            AssertJsonText(Field, 'type', 'string');
            GetNamedMember(Response, 'fields', 'name', 'postToGL', Field);
            AssertJsonText(Field, 'type', 'boolean');
        end else begin
            GetNamedMember(Response, 'fields', 'name', 'postingDateFilter', Field);
            AssertJsonText(Field, 'type', 'string');
            GetNamedMember(Response, 'fields', 'name', 'postedValueEntryCount', Field);
            AssertJsonText(Field, 'type', 'integer');
            GetNamedMember(Response, 'fields', 'name', 'remainingValueEntryCount', Field);
            AssertJsonText(Field, 'type', 'integer');
            GetNamedMember(Response, 'fields', 'name', 'posted', Field);
            AssertJsonText(Field, 'type', 'boolean');
        end;
    end;

    local procedure AssertJsonText(Value: JsonObject; Name: Text; Expected: Text)
    var
        Token: JsonToken;
    begin
        LibraryAssert.IsTrue(Value.Get(Name, Token), 'Missing response field ' + Name + '.');
        LibraryAssert.IsTrue(Token.IsValue(), Name + ' must be scalar.');
        LibraryAssert.AreEqual(Expected, Token.AsValue().AsText(), Name + ' mismatch.');
    end;

    local procedure ConfirmationParameterCount(): Integer
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        if Parts.SupportsConfirmation() then
            exit(1);
        exit(0);
    end;

    local procedure InitializeLanguage()
    begin
        // A failed test skips its own restore, so every test starts in the language of the test session.
        if SessionLanguageId = 0 then
            SessionLanguageId := GlobalLanguage();
        GlobalLanguage(SessionLanguageId);
    end;
}
