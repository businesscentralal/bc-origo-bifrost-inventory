namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>Issue 306: PreviewPost is an Outbound, chargeable read in discovery and dispatcher execution.</summary>
codeunit 97913 "Inv. 306 Preview Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";

    /// <summary>AC1/AC3/AC5: English catalogue and help declare all five previews as chargeable Outbound reads.</summary>
    [Test]
    procedure DiscoveryEnglish()
    begin
        // Story 306 AC1/AC3/AC5 | Time: independent | Risk: discovery retains an inbound preview contract.
        VerifyDiscovery(1033);
    end;

    /// <summary>AC1/AC3/AC5: Icelandic catalogue and help retain the same machine contract.</summary>
    [Test]
    procedure DiscoveryIcelandic()
    begin
        // Story 306 AC1/AC3/AC5 | Time: independent | Risk: localized discovery changes direction or effect.
        VerifyDiscovery(1039);
    end;

    /// <summary>AC2/AC3: missing targets are refused through the dispatcher without ledger or journal writes.</summary>
    [Test]
    procedure MissingTargetEnglish()
    begin
        // Story 306 AC2/AC3 | Time: independent | Risk: read routing accepts an incomplete posting request.
        VerifyRefusals(1033, false);
    end;

    /// <summary>AC2/AC3: missing targets in Icelandic are refused without ledger or journal writes.</summary>
    [Test]
    procedure MissingTargetIcelandic()
    begin
        // Story 306 AC2/AC3 | Time: independent | Risk: localized read routing bypasses target validation.
        VerifyRefusals(1039, false);
    end;

    /// <summary>AC2/AC3: invalid selector types are refused without ledger or journal writes.</summary>
    [Test]
    procedure InvalidSelectorEnglish()
    begin
        // Story 306 AC2/AC3 | Time: independent | Risk: malformed data reaches native posting.
        VerifyRefusals(1033, true);
    end;

    /// <summary>AC2/AC3: invalid selector types in Icelandic are refused without ledger or journal writes.</summary>
    [Test]
    procedure InvalidSelectorIcelandic()
    begin
        // Story 306 AC2/AC3 | Time: independent | Risk: localized malformed data reaches native posting.
        VerifyRefusals(1039, true);
    end;

    local procedure VerifyDiscovery(LanguageId: Integer)
    var
        Implementation: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Response: JsonObject;
        Row: JsonObject;
        Effect: JsonObject;
        Token: JsonToken;
        SavedLanguage: Integer;
        TypeName: Text;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        foreach MessageType in PreviewTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Implementation := MessageType;
            Assert.AreEqual(Enum::"Msg Direction ori"::Outbound, Implementation.GetMessageDirection(), TypeName);
            Clear(Request);
            Clear(Response);
            Request.Add('lcid', LanguageId);
            Helper.ProcessMessage("Message Type ori"::"Help.MessageTypes.Get", CopyStr(TypeName, 1, 250), Request, Response);
            Row := OnlyRow(Response);
            Assert.AreEqual(TypeName, TextOf(Row, 'name'), 'Catalogue resolves the requested type.');
            Assert.AreEqual('Outbound', TextOf(Row, 'messageDirection'), TypeName + ' catalogue direction.');
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Help.Implementation.Get", CopyStr(TypeName, 1, 250), Request, Response);
            Row := OnlyRow(Response);
            Assert.AreEqual('Success', TextOf(Row, 'status'), TypeName + ' help resolves.');
            Assert.AreEqual('Outbound', TextOf(Row, 'messageDirection'), TypeName + ' help direction.');
            Row.Get('chargeable', Token);
            Assert.IsTrue(Token.AsValue().AsBoolean(), TypeName + ' remains chargeable.');
            Row.Get('effect', Token);
            Effect := Token.AsObject();
            Assert.AreEqual('read', TextOf(Effect, 'effect'), TypeName + ' effect.');
            Assert.IsTrue(TextOf(Row, 'notes').Contains('Outbound'), TypeName + ' help names the migration.');
        end;
        GlobalLanguage(SavedLanguage);
    end;

    local procedure VerifyRefusals(LanguageId: Integer; InvalidSelector: Boolean)
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        GLEntry: Record "G/L Entry";
        JournalLine: Record "Item Journal Line";
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Response: JsonObject;
        SavedLanguage: Integer;
        ItemEntriesBefore: Integer;
        ValueEntriesBefore: Integer;
        GLEntriesBefore: Integer;
        JournalLinesBefore: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ItemEntriesBefore := ItemLedgerEntry.Count();
        ValueEntriesBefore := ValueEntry.Count();
        GLEntriesBefore := GLEntry.Count();
        JournalLinesBefore := JournalLine.Count();
        foreach MessageType in PreviewTypes() do begin
            Clear(Request);
            Clear(Response);
            if InvalidSelector then
                case MessageType of
                    MessageType::"Inventory.TransferOrder.PreviewPost":
                        Request.Add('transferOrderNo', 123);
                    MessageType::"Inventory.AssemblyOrder.PreviewPost":
                        Request.Add('assemblyOrderNo', 123);
                    MessageType::"Inventory.Reclassification.PreviewPost":
                        Request.Add('journalTemplateName', 123);
                    else
                        Request.Add('templateName', 123);
                end;
            Helper.ProcessMessage(MessageType, '', Request, Response);
            Assert.AreEqual('Error', TextOf(Response, 'status'), Format(Response));
            Assert.AreNotEqual('', TextOf(Response, 'code'), 'Refusal has a machine code.');
            Assert.AreNotEqual('ConfirmationRequired', TextOf(Response, 'code'), 'Read preview has no irreversible confirmation.');
            Assert.AreEqual(ItemEntriesBefore, ItemLedgerEntry.Count(), 'No item ledger writes.');
            Assert.AreEqual(ValueEntriesBefore, ValueEntry.Count(), 'No value ledger writes.');
            Assert.AreEqual(GLEntriesBefore, GLEntry.Count(), 'No G/L writes.');
            Assert.AreEqual(JournalLinesBefore, JournalLine.Count(), 'No journal writes.');
        end;
        GlobalLanguage(SavedLanguage);
    end;

    local procedure OnlyRow(Response: JsonObject): JsonObject
    var
        Token: JsonToken;
        Rows: JsonArray;
    begin
        Assert.AreEqual('Success', TextOf(Response, 'status'), Format(Response));
        Response.Get('result', Token);
        Rows := Token.AsArray();
        Assert.AreEqual(1, Rows.Count(), 'One type is returned.');
        Rows.Get(0, Token);
        exit(Token.AsObject());
    end;

    local procedure TextOf(Value: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Value.Get(Name, Token), Name + ' is present.');
        exit(Token.AsValue().AsText());
    end;

    local procedure TypeNameOf(MessageType: Enum "Message Type ori"): Text
    begin
        exit(Enum::"Message Type ori".Names().Get(Enum::"Message Type ori".Ordinals().IndexOf(MessageType.AsInteger())));
    end;

    local procedure PreviewTypes() Types: List of [Enum "Message Type ori"]
    begin
        Types.Add("Message Type ori"::"Inventory.TransferOrder.PreviewPost");
        Types.Add("Message Type ori"::"Inventory.AssemblyOrder.PreviewPost");
        Types.Add("Message Type ori"::"Inventory.Revaluation.PreviewPost");
        Types.Add("Message Type ori"::"Inventory.PhysInventory.PreviewPost");
        Types.Add("Message Type ori"::"Inventory.Reclassification.PreviewPost");
    end;
}
