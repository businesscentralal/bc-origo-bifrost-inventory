namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.History;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Attribute;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Item.Substitution;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// One refusal test per message type (#343). Each caller has every right that the type checks except one,
/// runs the type and gets PermissionDenied without data. The company switch is on, so IsEnabled is false because of the right.
/// </summary>
codeunit 97914 "Inv. Perm. Refusal Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        DomainSetup: Codeunit "Inventory Test Library ori";
        Assert: Codeunit "Library Assert";

    /// <summary>Inventory.AdjustCost.Run refuses a caller who has every right except the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure AdjustCostRun_NoInvPost_Refused()
    var
        Item: Record Item;
        InvPosting: Record "Inv. Posting ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(Item.WritePermission(), 'The caller has write on Item.');
        Assert.IsTrue(InvPosting.ReadPermission(), 'The caller has read on the posting token.');
        Assert.IsFalse(InvPosting.WritePermission(), 'The caller lacks write on the posting token.');
        AssertRefused("Message Type ori"::"Inventory.AdjustCost.Run");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.AdjustCost.Run");
    end;

    /// <summary>Inventory.CostToGL.Post refuses a caller who has every right except the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure CostToGLPost_NoInvPost_Refused()
    var
        Item: Record Item;
        InvPosting: Record "Inv. Posting ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(Item.WritePermission(), 'The caller has write on Item.');
        Assert.IsTrue(InvPosting.ReadPermission(), 'The caller has read on the posting token.');
        Assert.IsFalse(InvPosting.WritePermission(), 'The caller lacks write on the posting token.');
        AssertRefused("Message Type ori"::"Inventory.CostToGL.Post");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.CostToGL.Post");
    end;

    /// <summary>Inventory.CostToGL.Test refuses a caller who has every right except the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure CostToGLTest_NoInvPost_Refused()
    var
        Item: Record Item;
        InvPosting: Record "Inv. Posting ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(Item.WritePermission(), 'The caller has write on Item.');
        Assert.IsTrue(InvPosting.ReadPermission(), 'The caller has read on the posting token.');
        Assert.IsFalse(InvPosting.WritePermission(), 'The caller lacks write on the posting token.');
        AssertRefused("Message Type ori"::"Inventory.CostToGL.Test");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.CostToGL.Test");
    end;

    /// <summary>Inventory.AssemblyOrder.Post refuses a caller who has every right except the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure AssemblyOrderPost_NoInvPost_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        InvPosting: Record "Inv. Posting ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(AssemblyHeader.WritePermission(), 'The caller has write on Assembly Header.');
        Assert.IsTrue(InvPosting.ReadPermission(), 'The caller has read on the posting token.');
        Assert.IsFalse(InvPosting.WritePermission(), 'The caller lacks write on the posting token.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Post");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.AssemblyOrder.Post");
    end;

    /// <summary>Inventory.Assembly.UndoPost refuses a caller who has every right except the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure AssemblyUndoPost_NoInvPost_Refused()
    var
        PostedAssemblyHeader: Record "Posted Assembly Header";
        InvPosting: Record "Inv. Posting ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(PostedAssemblyHeader.WritePermission(), 'The caller has write on Posted Assembly Header.');
        Assert.IsTrue(InvPosting.ReadPermission(), 'The caller has read on the posting token.');
        Assert.IsFalse(InvPosting.WritePermission(), 'The caller lacks write on the posting token.');
        AssertRefused("Message Type ori"::"Inventory.Assembly.UndoPost");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.Assembly.UndoPost");
    end;

    /// <summary>Inventory.PhysInventory.PreviewPost refuses a caller who has the journal rights but not the item posting right BIFROST ItemPost ori.</summary>
    [Test]
    procedure PhysInventoryPreviewPost_NoItemPost_Refused()
    var
        ItemJournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(ItemJournalLine.ReadPermission(), 'The caller has read on Item Journal Line.');
        Assert.IsTrue(ItemJournalLine.WritePermission(), 'The caller has write on Item Journal Line.');
        Assert.AreEqual('Item Posting Gate', ReadText(AssertRefused("Message Type ori"::"Inventory.PhysInventory.PreviewPost"), 'expected'), 'The refusal names the missing item posting right.');
        AssertEnabledWith(LowerPermissions, 'BIFROST ItemPost ori', "Message Type ori"::"Inventory.PhysInventory.PreviewPost");
    end;

    /// <summary>Inventory.PhysInventory.Post refuses a caller who has the journal rights but not the item posting right BIFROST ItemPost ori.</summary>
    [Test]
    procedure PhysInventoryPost_NoItemPost_Refused()
    var
        ItemJournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(ItemJournalLine.ReadPermission(), 'The caller has read on Item Journal Line.');
        Assert.IsTrue(ItemJournalLine.WritePermission(), 'The caller has write on Item Journal Line.');
        Assert.AreEqual('Item Posting Gate', ReadText(AssertRefused("Message Type ori"::"Inventory.PhysInventory.Post"), 'expected'), 'The refusal names the missing item posting right.');
        AssertEnabledWith(LowerPermissions, 'BIFROST ItemPost ori', "Message Type ori"::"Inventory.PhysInventory.Post");
    end;

    /// <summary>Inventory.AssemblyOrder.Create refuses a caller who reads Assembly Header but cannot change it.</summary>
    [Test]
    procedure AssemblyOrderCreate_NoAssemblyHeaderWrite_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(AssemblyHeader.ReadPermission(), 'The caller has read on Assembly Header.');
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Create");
    end;

    /// <summary>Inventory.AssemblyOrder.RefreshLines refuses a caller who reads Assembly Header but cannot change it.</summary>
    [Test]
    procedure AssemblyOrderRefreshLines_NoAssemblyHeaderWrite_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(AssemblyHeader.ReadPermission(), 'The caller has read on Assembly Header.');
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines");
    end;

    /// <summary>Inventory.AssemblyOrder.Release refuses a caller who reads Assembly Header but cannot change it.</summary>
    [Test]
    procedure AssemblyOrderRelease_NoAssemblyHeaderWrite_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(AssemblyHeader.ReadPermission(), 'The caller has read on Assembly Header.');
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Release");
    end;

    /// <summary>Inventory.AssemblyOrder.Reopen refuses a caller who reads Assembly Header but cannot change it.</summary>
    [Test]
    procedure AssemblyOrderReopen_NoAssemblyHeaderWrite_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(AssemblyHeader.ReadPermission(), 'The caller has read on Assembly Header.');
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Reopen");
    end;

    /// <summary>Inventory.Attribute.Create refuses a caller who reads Item Attribute Value Mapping but cannot change it.</summary>
    [Test]
    procedure AttributeCreate_NoItemAttributeValueMappingWrite_Refused()
    var
        ItemAttributeValueMapping: Record "Item Attribute Value Mapping";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Attributes);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(ItemAttributeValueMapping.ReadPermission(), 'The caller has read on Item Attribute Value Mapping.');
        Assert.IsFalse(ItemAttributeValueMapping.WritePermission(), 'The caller lacks write on Item Attribute Value Mapping.');
        AssertRefused("Message Type ori"::"Inventory.Attribute.Create");
    end;

    /// <summary>Inventory.Attribute.Update refuses a caller who reads Item Attribute Value Mapping but cannot change it.</summary>
    [Test]
    procedure AttributeUpdate_NoItemAttributeValueMappingWrite_Refused()
    var
        ItemAttributeValueMapping: Record "Item Attribute Value Mapping";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Attributes);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(ItemAttributeValueMapping.ReadPermission(), 'The caller has read on Item Attribute Value Mapping.');
        Assert.IsFalse(ItemAttributeValueMapping.WritePermission(), 'The caller lacks write on Item Attribute Value Mapping.');
        AssertRefused("Message Type ori"::"Inventory.Attribute.Update");
    end;

    /// <summary>Inventory.AttributeDefinition.Create refuses a caller who reads Item Attribute but cannot change it.</summary>
    [Test]
    procedure AttributeDefinitionCreate_NoItemAttributeWrite_Refused()
    var
        ItemAttribute: Record "Item Attribute";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Attributes);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(ItemAttribute.ReadPermission(), 'The caller has read on Item Attribute.');
        Assert.IsFalse(ItemAttribute.WritePermission(), 'The caller lacks write on Item Attribute.');
        AssertRefused("Message Type ori"::"Inventory.AttributeDefinition.Create");
    end;

    /// <summary>Inventory.Period.Close refuses a caller who reads Inventory Period but cannot change it.</summary>
    [Test]
    procedure PeriodClose_NoInventoryPeriodWrite_Refused()
    var
        InventoryPeriod: Record "Inventory Period";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::InventoryPeriod);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(InventoryPeriod.ReadPermission(), 'The caller has read on Inventory Period.');
        Assert.IsFalse(InventoryPeriod.WritePermission(), 'The caller lacks write on Inventory Period.');
        AssertRefused("Message Type ori"::"Inventory.Period.Close");
    end;

    /// <summary>Inventory.Period.Reopen refuses a caller who reads Inventory Period but cannot change it.</summary>
    [Test]
    procedure PeriodReopen_NoInventoryPeriodWrite_Refused()
    var
        InventoryPeriod: Record "Inventory Period";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::InventoryPeriod);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsTrue(InventoryPeriod.ReadPermission(), 'The caller has read on Inventory Period.');
        Assert.IsFalse(InventoryPeriod.WritePermission(), 'The caller lacks write on Inventory Period.');
        AssertRefused("Message Type ori"::"Inventory.Period.Reopen");
    end;

    /// <summary>Inventory.PhysInventory.Record refuses a caller who reads Item Journal Line but cannot change it.</summary>
    [Test]
    procedure PhysInventoryRecord_NoItemJournalLineWrite_Refused()
    var
        ItemJournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(ItemJournalLine.ReadPermission(), 'The caller has read on Item Journal Line.');
        Assert.IsFalse(ItemJournalLine.WritePermission(), 'The caller lacks write on Item Journal Line.');
        AssertRefused("Message Type ori"::"Inventory.PhysInventory.Record");
    end;

    /// <summary>Inventory.PhysInventory.RecordCount refuses a caller who reads Item Journal Line but cannot change it.</summary>
    [Test]
    procedure PhysInventoryRecordCount_NoItemJournalLineWrite_Refused()
    var
        ItemJournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(ItemJournalLine.ReadPermission(), 'The caller has read on Item Journal Line.');
        Assert.IsFalse(ItemJournalLine.WritePermission(), 'The caller lacks write on Item Journal Line.');
        AssertRefused("Message Type ori"::"Inventory.PhysInventory.RecordCount");
    end;

    /// <summary>Inventory.ItemReference.Set refuses a caller who reads Item Reference but cannot change it.</summary>
    [Test]
    procedure ItemReferenceSet_NoItemReferenceWrite_Refused()
    var
        ItemReference: Record "Item Reference";
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemReference);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(ItemReference.ReadPermission(), 'The caller has read on Item Reference.');
        Assert.IsFalse(ItemReference.WritePermission(), 'The caller lacks write on Item Reference.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.ItemReference.Set"));
    end;

    /// <summary>Inventory.ItemUnitOfMeasure.Create refuses a caller who reads Item Unit of Measure but cannot change it.</summary>
    [Test]
    procedure ItemUnitOfMeasureCreate_NoItemUnitofMeasureWrite_Refused()
    var
        ItemUnitofMeasure: Record "Item Unit of Measure";
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(Item.ReadPermission(), 'The caller has read on Item.');
        Assert.IsTrue(ItemLedgerEntry.ReadPermission(), 'The caller has read on Item Ledger Entry.');
        Assert.IsTrue(ItemUnitofMeasure.ReadPermission(), 'The caller has read on Item Unit of Measure.');
        Assert.IsFalse(ItemUnitofMeasure.WritePermission(), 'The caller lacks write on Item Unit of Measure.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.ItemUnitOfMeasure.Create"));
    end;

    /// <summary>Inventory.ItemVariant.Create refuses a caller who reads Item Variant but cannot change it.</summary>
    [Test]
    procedure ItemVariantCreate_NoItemVariantWrite_Refused()
    var
        ItemVariant: Record "Item Variant";
        Item: Record Item;
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(Item.ReadPermission(), 'The caller has read on Item.');
        Assert.IsTrue(ItemVariant.ReadPermission(), 'The caller has read on Item Variant.');
        Assert.IsFalse(ItemVariant.WritePermission(), 'The caller lacks write on Item Variant.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.ItemVariant.Create"));
    end;

    /// <summary>Inventory.NonstockItem.Create refuses a caller who reads Nonstock Item but cannot change it.</summary>
    [Test]
    procedure NonstockItemCreate_NoNonstockItemWrite_Refused()
    var
        NonstockItem: Record "Nonstock Item";
        Item: Record Item;
        ItemUnitofMeasure: Record "Item Unit of Measure";
        ItemTempl: Record "Item Templ.";
        NonstockItemSetup: Record "Nonstock Item Setup";
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::CatalogItems);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Nonstock');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(Item.WritePermission(), 'The caller has write on Item.');
        Assert.IsTrue(ItemUnitofMeasure.WritePermission(), 'The caller has write on Item Unit of Measure.');
        Assert.IsTrue(ItemTempl.ReadPermission(), 'The caller has read on Item Templ..');
        Assert.IsTrue(NonstockItemSetup.ReadPermission(), 'The caller has read on Nonstock Item Setup.');
        Assert.IsTrue(NonstockItem.ReadPermission(), 'The caller has read on Nonstock Item.');
        Assert.IsFalse(NonstockItem.WritePermission(), 'The caller lacks write on Nonstock Item.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.NonstockItem.Create"));
    end;

    /// <summary>Inventory.AssemblyOrder.PreviewPost refuses a caller who cannot read Assembly Header.</summary>
    [Test]
    procedure AssemblyOrderPreviewPost_NoAssemblyHeaderRead_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Assert.IsFalse(AssemblyHeader.ReadPermission(), 'The caller lacks read on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost");
    end;

    /// <summary>Inventory.AssemblyOrder.Statistics refuses a caller who cannot read Assembly Header.</summary>
    [Test]
    procedure AssemblyOrderStatistics_NoAssemblyHeaderRead_Refused()
    var
        AssemblyHeader: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Assembly);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        Assert.IsFalse(AssemblyHeader.ReadPermission(), 'The caller lacks read on Assembly Header.');
        AssertRefused("Message Type ori"::"Inventory.AssemblyOrder.Statistics");
    end;

    /// <summary>Inventory.Attribute.Get refuses a caller who cannot read Item.</summary>
    [Test]
    procedure AttributeGet_NoItemRead_Refused()
    var
        Item: Record Item;
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Attributes);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Assert.IsFalse(Item.ReadPermission(), 'The caller lacks read on Item.');
        AssertRefused("Message Type ori"::"Inventory.Attribute.Get");
    end;

    /// <summary>Inventory.Period.Get refuses a caller who cannot read Inventory Period.</summary>
    [Test]
    procedure PeriodGet_NoInventoryPeriodRead_Refused()
    var
        InventoryPeriod: Record "Inventory Period";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::InventoryPeriod);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Exec');
        Assert.IsFalse(InventoryPeriod.ReadPermission(), 'The caller lacks read on Inventory Period.');
        AssertRefused("Message Type ori"::"Inventory.Period.Get");
    end;

    /// <summary>Inventory.PhysInventory.Check refuses a caller who cannot read Item Journal Line.</summary>
    [Test]
    procedure PhysInventoryCheck_NoItemJournalLineRead_Refused()
    var
        ItemJournalLine: Record "Item Journal Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        Assert.IsFalse(ItemJournalLine.ReadPermission(), 'The caller lacks read on Item Journal Line.');
        AssertRefused("Message Type ori"::"Inventory.PhysInventory.Check");
    end;

    /// <summary>Inventory.AgedInventory.Get refuses a caller who cannot read Item Ledger Entry.</summary>
    [Test]
    procedure AgedInventoryGet_NoItemLedgerEntryRead_Refused()
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        Item: Record Item;
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Item');
        Assert.IsTrue(Item.ReadPermission(), 'The caller has read on Item.');
        Assert.IsFalse(ItemLedgerEntry.ReadPermission(), 'The caller lacks read on Item Ledger Entry.');
        AssertRefused("Message Type ori"::"Inventory.AgedInventory.Get");
    end;

    /// <summary>Inventory.AgedInventory.Get refuses a caller who cannot read Item. This check comes after the licence check, so the call runs through the normal dispatch.</summary>
    [Test]
    procedure AgedInventoryGet_NoItemRead_Refused()
    var
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse No Item');
        Assert.IsTrue(ItemLedgerEntry.ReadPermission(), 'The caller has read on Item Ledger Entry.');
        Assert.IsFalse(Item.ReadPermission(), 'The caller lacks read on Item.');
        AssertNextStep(AssertRefusedLicensed("Message Type ori"::"Inventory.AgedInventory.Get"));
    end;

    /// <summary>Inventory.ItemVariant.Get refuses a caller who cannot read Item Variant.</summary>
    [Test]
    procedure ItemVariantGet_NoItemVariantRead_Refused()
    var
        ItemVariant: Record "Item Variant";
        Item: Record Item;
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Item');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(Item.ReadPermission(), 'The caller has read on Item.');
        Assert.IsFalse(ItemVariant.ReadPermission(), 'The caller lacks read on Item Variant.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.ItemVariant.Get"));
    end;

    /// <summary>Inventory.ItemSubstitution.Get refuses a caller who cannot read Item Substitution.</summary>
    [Test]
    procedure ItemSubstitutionGet_NoItemSubstitutionRead_Refused()
    var
        ItemSubstitution: Record "Item Substitution";
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        ItemLedgerEntry: Record "Item Ledger Entry";
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemSubstitution);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse Item');
        LowerPermissions.AddPermissionSet('Inv Refuse No Item');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(Item.ReadPermission(), 'The caller has read on Item.');
        Assert.IsTrue(ItemVariant.ReadPermission(), 'The caller has read on Item Variant.');
        Assert.IsTrue(ItemLedgerEntry.ReadPermission(), 'The caller has read on Item Ledger Entry.');
        Assert.IsFalse(ItemSubstitution.ReadPermission(), 'The caller lacks read on Item Substitution.');
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.ItemSubstitution.Get"));
    end;

    /// <summary>Inventory.AvailabilityByEvent.Get refuses a caller who cannot read Item. This check comes after the licence check, so the call runs through the normal dispatch.</summary>
    [Test]
    procedure AvailabilityByEventGet_NoItemRead_Refused()
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        Location: Record Location;
        InventorySetup: Record "Inventory Setup ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Availability);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Read ori');
        LowerPermissions.AddPermissionSet('Inv Refuse No Item');
        Assert.IsTrue(InventorySetup.ReadPermission(), 'The caller has read on Inventory Setup.');
        Assert.IsTrue(ItemVariant.ReadPermission(), 'The caller has read on Item Variant.');
        Assert.IsTrue(Location.ReadPermission(), 'The caller has read on Location.');
        Assert.IsFalse(Item.ReadPermission(), 'The caller lacks read on Item.');
        AssertNextStep(AssertRefusedLicensed("Message Type ori"::"Inventory.AvailabilityByEvent.Get"));
    end;

    local procedure PrepareDomain(var LowerPermissions: Codeunit "Library - Lower Permissions"; Domain: Enum "Inventory Domain ori")
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        // The switch is turned on before the caller is lowered, because the lowered caller cannot change the setup.
        LowerPermissions.SetOutsideO365Scope();
        InventorySetup.InsertIfNotExists();
        case Domain of
            Domain::Assembly:
                InventorySetup.Assembly := true;
            Domain::Attributes:
                InventorySetup.Attributes := true;
            Domain::Availability:
                InventorySetup.Availability := true;
            Domain::CatalogItems:
                InventorySetup."Catalog Items" := true;
            Domain::Costing:
                InventorySetup.Costing := true;
            Domain::InventoryPeriod:
                InventorySetup."Inventory Period" := true;
            Domain::ItemReference:
                InventorySetup."Item Reference" := true;
            Domain::ItemSubstitution:
                InventorySetup."Item Substitution" := true;
            Domain::PhysInventory:
                InventorySetup."Phys. Inventory" := true;
        end;
        InventorySetup.Modify(true);
        Assert.IsTrue(InventorySetup.IsDomainEnabled(Domain), 'The company switch is on.');
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori") Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        Impl := MessageType;
        Assert.IsFalse(Impl.IsEnabled(), 'The type is not offered to a caller without the right.');
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertRefusalWithoutData(Response);
    end;

    local procedure AssertRefusedLicensed(MessageType: Enum "Message Type ori") Response: JsonObject
    var
        Impl: Interface "Msg Interface ori";
        Request: JsonObject;
    begin
        Impl := MessageType;
        Assert.IsFalse(Impl.IsEnabled(), 'The type is not offered to a caller without the right.');
        Response := DomainSetup.ExecuteType(MessageType, '', Request, false);
        AssertRefusalWithoutData(Response);
    end;

    local procedure AssertEnabledWith(var LowerPermissions: Codeunit "Library - Lower Permissions"; PostingSet: Code[20]; MessageType: Enum "Message Type ori")
    var
        Impl: Interface "Msg Interface ori";
    begin
        // Proves that the posting right was the only one missing.
        LowerPermissions.AddPermissionSet(PostingSet);
        Impl := MessageType;
        Assert.IsTrue(Impl.IsEnabled(), 'The type is offered when the posting right is added.');
    end;

    local procedure AssertRefusalWithoutData(Response: JsonObject)
    var
        StandardFields: List of [Text];
        FieldName: Text;
        Payload: Text;
    begin
        Response.WriteTo(Payload);
        Assert.AreEqual('Error', ReadText(Response, 'status'), Payload);
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), Payload);
        Assert.AreNotEqual('', ReadText(Response, 'error'), Payload);
        StandardFields.AddRange('status', 'code', 'error', 'parameter', 'received', 'expected', 'nextStep', 'hint');
        foreach FieldName in Response.Keys() do
            Assert.IsTrue(StandardFields.Contains(FieldName), 'The refusal has a field that is not a standard error field: ' + Payload);
    end;

    local procedure AssertNextStep(Response: JsonObject)
    begin
        Assert.AreNotEqual('', ReadText(Response, 'nextStep'), 'The refusal tells the caller what to do next.');
    end;

    local procedure ReadText(Response: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(FieldName, Token) then
            exit(Token.AsValue().AsText());
    end;
}
