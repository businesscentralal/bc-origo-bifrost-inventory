namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;
using Origo.Bifrost.Inventory;

using System.TestLibraries.Utilities;

/// <summary>
/// Catalogue quality guard (inventory#152): every Inventory message type must describe itself in translatable text.
/// The description, selection description and keywords are read through the catalogue interfaces in 1033 and 1039:
/// they must be non-empty, must differ between the languages (Icelandic is present), and a text that the compiler
/// marks as Locked cannot be translated, so a Locked catalogue label fails here.
/// </summary>
codeunit 96971 "Inv. Catalogue Quality Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>Every Inventory type has a description, selection description and keywords, translated at 1039.</summary>
    [Test]
    procedure EveryType_CatalogueTextsTranslatableAt1039()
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
        CheckCount: Integer;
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
            Assert.AreNotEqual('', EnglishDescription, TypeName + ' has a description at 1033.');
            Assert.AreNotEqual('', EnglishSelection, TypeName + ' has a selection description at 1033.');
            Assert.AreNotEqual('', EnglishKeywords, TypeName + ' has keywords at 1033.');
            Assert.AreNotEqual('', Implementation.GetDescription(), TypeName + ' has a description at 1039.');
            Assert.AreNotEqual('', Discovery.GetSelectionDescription(), TypeName + ' has a selection description at 1039.');
            Assert.AreNotEqual('', Discovery.GetKeywords(), TypeName + ' has keywords at 1039.');
            Assert.AreNotEqual(EnglishDescription, Implementation.GetDescription(), TypeName + ' description at 1039 differs from 1033.');
            Assert.AreNotEqual(EnglishSelection, Discovery.GetSelectionDescription(), TypeName + ' selection description at 1039 differs from 1033.');
            Assert.AreNotEqual(EnglishKeywords, Discovery.GetKeywords(), TypeName + ' keywords at 1039 differ from 1033.');
            GlobalLanguage(OriginalLanguage);
            TypeCount += 1;
            CheckCount += 9;
        end;
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(TypeCount >= 62, 'Every Inventory type is checked (' + Format(TypeCount) + ').');
        Assert.IsTrue(CheckCount >= 531, 'All catalogue texts of every type are checked in both languages.');
    end;

    /// <summary>The Icelandic catalogue texts are real translations, not a second copy of the English text.</summary>
    [Test]
    procedure EveryType_CatalogueTextsAreNotCopyPasted()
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
            Assert.AreNotEqual(EnglishDescription, Implementation.GetDescription(), TypeName + ' description at 1039 differs from 1033.');
            Assert.AreNotEqual(EnglishSelection, Discovery.GetSelectionDescription(), TypeName + ' selection description at 1039 differs from 1033.');
            Assert.AreNotEqual(EnglishKeywords, Discovery.GetKeywords(), TypeName + ' keywords at 1039 differ from 1033.');
            GlobalLanguage(OriginalLanguage);
            TypeCount += 1;
        end;
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(TypeCount >= 62, 'Every Inventory type is checked (' + Format(TypeCount) + ').');
    end;

    /// <summary>Every app-owned type is searchable by all of its Icelandic keyword phrases within the catalogue limit.</summary>
    [Test]
    procedure Scenario_289_AC01_AC02_AllIcelandicPhrasesInDescription()
    var
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        OriginalLanguage: Integer;
        TypeCount: Integer;
        TypeName: Text;
        EnglishDescription: Text;
        EnglishKeywords: Text;
        Description: Text;
        Keywords: Text;
        Phrase: Text;
    begin
        // Story #289, AC01/AC02/AC03 | Time: independent | Risk: pure catalogue metadata; no document execution.
        OriginalLanguage := GlobalLanguage();
        foreach MessageType in InventoryTypes() do begin
            TypeName := TypeNameOf(MessageType);
            Implementation := MessageType;
            Discovery := MessageType;
            GlobalLanguage(1033);
            EnglishDescription := Implementation.GetDescription();
            EnglishKeywords := Discovery.GetKeywords();
            GlobalLanguage(1039);
            Description := Implementation.GetDescription();
            Keywords := Discovery.GetKeywords();
            Assert.AreNotEqual('', Keywords.Trim(), TypeName + ' needs Icelandic keywords.');
            Assert.AreNotEqual(EnglishKeywords, Keywords, TypeName + ' keywords must be translated.');
            Assert.AreNotEqual(EnglishDescription, Description, TypeName + ' description must be translated.');
            Assert.IsTrue(StrLen(Description) <= 250, TypeName + ' description fits the catalogue.');
            foreach Phrase in Keywords.Split(',') do begin
                Phrase := Phrase.Trim().ToLower();
                Assert.AreNotEqual('', Phrase, TypeName + ' has no blank keyword entry.');
                Assert.IsTrue(Description.ToLower().Contains(Phrase), TypeName + ' description must contain search phrase: ' + Phrase);
            end;
            TypeCount += 1;
        end;
        GlobalLanguage(OriginalLanguage);
        Assert.IsTrue(TypeCount >= 97, 'Every app-owned message type is checked.');
    end;

    /// <summary>The release and reopen types use the status caption of Business Central ("Útgefin") in full texts at 1039; the English texts are unchanged.</summary>
    [Test]
    procedure Scenario_342_AC01_AC02_AC04_OrderTypesUseReleasedTerm()
    var
        AsmReleaseKeywordsTok: Label 'gefa út samsetningarpöntun, losa samsetningarpöntun, staðfesta samsetningarpöntun, samsetning tilbúin', Locked = true;
        AsmReopenKeywordsTok: Label 'opna samsetningarpöntun aftur, breyta útgefinni samsetningu, breyta staðfestri samsetningu, aflæsa samsetningarpöntun', Locked = true;
        TransferReleaseKeywordsTok: Label 'gefa út millifærslupöntun, losa millifærslupöntun, staðfesta millifærslupöntun, millifærsla tilbúin til afhendingar', Locked = true;
        TransferReopenKeywordsTok: Label 'opna millifærslupöntun aftur, breyta útgefinni millifærslu, breyta staðfestri millifærslu, aflæsa millifærslu', Locked = true;
    begin
        // Story #342, AC1/AC2/AC4 | Time: independent | Risk: pure catalogue metadata; no document execution.
        AssertCatalogueTexts("Message Type ori"::"Inventory.AssemblyOrder.Release", 1039,
            'Gefur út opna samsetningarpöntun svo hægt sé að bóka hana (staða Opin -> Útgefin). (' + AsmReleaseKeywordsTok + ').', AsmReleaseKeywordsTok,
            'Gefur út opna samsetningarpöntun svo hægt sé að bóka hana; notaðu Reopen til að breyta útgefinni pöntun.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.AssemblyOrder.Reopen", 1039,
            'Opnar útgefna samsetningarpöntun aftur svo hægt sé að breyta henni (staða Útgefin -> Opin). (' + AsmReopenKeywordsTok + ').', AsmReopenKeywordsTok,
            'Opnar útgefna samsetningarpöntun aftur til breytinga; notaðu Release til að undirbúa hana fyrir bókun á ný.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.TransferOrder.Release", 1039,
            'Gefur út millifærslupöntun og breytir stöðu hennar úr Opin í Útgefin. (' + TransferReleaseKeywordsTok + ').', TransferReleaseKeywordsTok,
            'Gefur út opna millifærslupöntun svo hægt sé að bóka hana; notaðu Reopen til að breyta útgefinni pöntun.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.TransferOrder.Reopen", 1039,
            'Opnar millifærslupöntun aftur og breytir stöðu hennar úr Útgefin í Opin. (' + TransferReopenKeywordsTok + ').', TransferReopenKeywordsTok,
            'Opnar útgefna millifærslupöntun aftur til breytinga; notaðu Release til að undirbúa hana fyrir bókun á ný.');

        AssertCatalogueTexts("Message Type ori"::"Inventory.AssemblyOrder.Release", 1033,
            'Releases an open assembly order so it can be posted (status Open -> Released).', 'release assembly order, assembly ready, lock the assembly order',
            'Releases an open assembly order so it can be posted; use Reopen to edit a released order.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.AssemblyOrder.Reopen", 1033,
            'Reopens a released assembly order so it can be edited again (status Released -> Open).', 'reopen assembly order, change released assembly, unlock assembly order',
            'Reopens a released assembly order for editing; use Release to prepare it for posting again.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.TransferOrder.Release", 1033,
            'Releases a transfer order, changing its status from Open to Released.', 'release transfer order, transfer ready to ship, lock the transfer',
            'Releases an open transfer order so it can be posted; use Reopen to edit a released order.');
        AssertCatalogueTexts("Message Type ori"::"Inventory.TransferOrder.Reopen", 1033,
            'Reopens a transfer order, changing its status from Released to Open.', 'reopen transfer order, change released transfer, unlock transfer',
            'Reopens a released transfer order for editing; use Release to prepare it for posting again.');
    end;

    /// <summary>Catalogue texts call an item attribute "eigind", as Business Central does; each attribute type keeps one search phrase with the old word.</summary>
    [Test]
    procedure Scenario_342_AC03_CatalogueUsesOneWordForAttribute()
    var
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        OriginalLanguage: Integer;
        OldWordTypeCount: Integer;
        Phrase: Text;
        Description: Text;
        Keywords: Text;
        SelectionDescription: Text;
    begin
        // Story #342, AC3 | Time: independent | Risk: pure catalogue metadata; no document execution.
        OriginalLanguage := GlobalLanguage();
        foreach MessageType in InventoryTypes() do begin
            Implementation := MessageType;
            Discovery := MessageType;
            GlobalLanguage(1039);
            Description := Implementation.GetDescription().ToLower();
            Keywords := Discovery.GetKeywords().ToLower();
            SelectionDescription := Discovery.GetSelectionDescription().ToLower();
            GlobalLanguage(OriginalLanguage);
            Phrase := KeptAttributePhrase(MessageType);
            if Phrase <> '' then begin
                Assert.IsTrue(Description.Contains(Phrase), TypeNameOf(MessageType) + ' description keeps the phrase: ' + Phrase);
                Assert.IsTrue(Keywords.Contains(Phrase), TypeNameOf(MessageType) + ' keywords keep the phrase: ' + Phrase);
                Assert.IsTrue(SelectionDescription.Contains('eigind'), TypeNameOf(MessageType) + ' selection text uses the word of Business Central.');
                Description := Description.Replace(Phrase, '');
                Keywords := Keywords.Replace(Phrase, '');
                OldWordTypeCount += 1;
            end;
            Assert.IsFalse((Description + Keywords + SelectionDescription).Contains('eiginlei'), TypeNameOf(MessageType) + ' uses a second word for attribute.');
        end;
        Assert.AreEqual(4, OldWordTypeCount, 'Attribute types with the old word as a search phrase.');
    end;

    /// <summary>The Attributes domain and its switch on Inventory Setup use the same word as Business Central.</summary>
    [Test]
    procedure Scenario_342_AC03_AC04_SetupCaptions()
    var
        InventorySetup: Record "Inventory Setup ori";
        OriginalLanguage: Integer;
        EnglishCaption: Text;
        IcelandicCaption: Text;
    begin
        // Story #342, AC3/AC4 | Time: independent | Risk: captions only; no setup record is read or written.
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        EnglishCaption := InventorySetup.FieldCaption(Attributes);
        GlobalLanguage(1039);
        IcelandicCaption := InventorySetup.FieldCaption(Attributes);
        GlobalLanguage(OriginalLanguage);
        Assert.AreEqual('Attributes', EnglishCaption, 'English caption');
        Assert.AreEqual('Eigindir', IcelandicCaption, 'Icelandic caption');
    end;

    local procedure AssertCatalogueTexts(MessageType: Enum "Message Type ori"; LanguageId: Integer; ExpectedDescription: Text; ExpectedKeywords: Text; ExpectedSelection: Text)
    var
        Implementation: Interface "Msg Interface ori";
        Discovery: Interface "Msg Discovery ori";
        OriginalLanguage: Integer;
        Description: Text;
        Keywords: Text;
        SelectionDescription: Text;
    begin
        Implementation := MessageType;
        Discovery := MessageType;
        OriginalLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Description := Implementation.GetDescription();
        Keywords := Discovery.GetKeywords();
        SelectionDescription := Discovery.GetSelectionDescription();
        GlobalLanguage(OriginalLanguage);
        Assert.AreEqual(ExpectedDescription, Description, TypeNameOf(MessageType) + ' description');
        Assert.AreEqual(ExpectedKeywords, Keywords, TypeNameOf(MessageType) + ' keywords');
        Assert.AreEqual(ExpectedSelection, SelectionDescription, TypeNameOf(MessageType) + ' selection text');
    end;

    local procedure KeptAttributePhrase(MessageType: Enum "Message Type ori"): Text
    begin
        case MessageType of
            "Message Type ori"::"Inventory.Attribute.Create":
                exit('stilla eiginleika vöru');
            "Message Type ori"::"Inventory.Attribute.Get":
                exit('skoða eiginleika vöru');
            "Message Type ori"::"Inventory.Attribute.Update":
                exit('uppfæra eiginleika vöru');
            "Message Type ori"::"Inventory.AttributeDefinition.Create":
                exit('skilgreina eiginleika vöru');
        end;
    end;

    /// <summary>Every message type of this app: its implementation id is its enum value inside the app object range.</summary>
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

    local procedure AppRangeFrom(): Integer
    begin
        exit(10076835);
    end;

    local procedure AppRangeTo(): Integer
    begin
        exit(10077034);
    end;

    local procedure TypeNameOf(MessageType: Enum "Message Type ori"): Text
    begin
        exit(Enum::"Message Type ori".Names().Get(Enum::"Message Type ori".Ordinals().IndexOf(MessageType.AsInteger())));
    end;
}
