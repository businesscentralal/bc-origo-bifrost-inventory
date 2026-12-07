namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Issue 307: bilingual Dispatcher coverage for read-only company setup status.</summary>
codeunit 97912 "Inventory App Status Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>AC2/AC3/AC4/AC5/AC6: MissingEnglish reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure MissingEnglish()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(0, 1033);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: MissingIcelandic reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure MissingIcelandic()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(0, 1039);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: DisabledEnglish reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure DisabledEnglish()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(1, 1033);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: DisabledIcelandic reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure DisabledIcelandic()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(1, 1039);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: ReadyEnglish reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure ReadyEnglish()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(2, 1033);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: ReadyIcelandic reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure ReadyIcelandic()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(2, 1039);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: OptionalEnglish reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure OptionalEnglish()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(3, 1033);
    end;

    /// <summary>AC2/AC3/AC4/AC5/AC6: OptionalIcelandic reports real domain readiness through the Dispatcher.</summary>
    [Test]
    procedure OptionalIcelandic()
    begin
        // Story 307 AC6 | Time: independent | Risk: optional domains or absent setup misreport readiness.
        VerifyStatus(3, 1039);
    end;

    /// <summary>AC1/AC6: another module's id receives no answer from the subscriber.</summary>
    [Test]
    procedure ForeignAppIgnored()
    var
        Helper: Codeunit "Assembly Order Test Helper";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        Helper.ProcessMessage("Message Type ori"::"Help.Apps.Get", 'Bifrost Foundation', Request, Response);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Format(Response));
        Response.Get('result', Token);
        Assert.AreEqual('assistedSetup', TextOf(Token.AsObject(), 'statusSource'), 'Inventory must not answer for Foundation.');
    end;

    /// <summary>AC6: overview uses the app answer for both buckets and omits detail-only data.</summary>
    [Test]
    procedure OverviewEnglish()
    begin
        // Story 307 AC6 | Time: independent | Risk: overview ignores the subscriber or leaks detail arrays.
        VerifyOverview(1033);
    end;

    /// <summary>AC6: overview uses the app answer for both buckets and omits detail-only data.</summary>
    [Test]
    procedure OverviewIcelandic()
    begin
        // Story 307 AC6 | Time: independent | Risk: overview ignores the subscriber or leaks detail arrays.
        VerifyOverview(1039);
    end;

    local procedure VerifyOverview(LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
        Helper: Codeunit "Assembly Order Test Helper";
        Request: JsonObject;
        Response: JsonObject;
        Result: JsonObject;
        Entry: JsonObject;
        Token: JsonToken;
        Entries: JsonArray;
        SavedLanguage: Integer;
        Ready: Boolean;
        Pass: Integer;
        Found: Boolean;
    begin
        Setup.DeleteAll(false);
        Setup.Init();
        Setup.Insert(false);
        for Pass := 1 to 2 do begin
            Ready := Pass = 2;
            Setup.Attributes := Ready;
            Setup.Modify(false);
            SavedLanguage := GlobalLanguage();
            GlobalLanguage(LanguageId);
            Clear(Response);
            Helper.ProcessMessage("Message Type ori"::"Help.Apps.Get", Request, Response);
            GlobalLanguage(SavedLanguage);
            Assert.AreEqual('Success', TextOf(Response, 'status'), Format(Response));
            Response.Get('result', Token);
            Result := Token.AsObject();
            if Ready then
                Result.Get('ready', Token)
            else
                Result.Get('setupNotFinished', Token);
            Entries := Token.AsArray();
            Found := false;
            foreach Token in Entries do begin
                Entry := Token.AsObject();
                if TextOf(Entry, 'name') = 'Bifrost Inventory' then begin
                    Found := true;
                    Assert.AreEqual('app', TextOf(Entry, 'statusSource'), 'Overview uses the app answer.');
                    Assert.IsFalse(Entry.Contains('setupSteps'), 'Steps are detail only.');
                    Assert.IsFalse(Entry.Contains('notes'), 'Notes are detail only.');
                    Assert.IsTrue(TextOf(Entry, 'nextStep') <> '', 'Overview gives the next action.');
                end;
            end;
            Assert.IsTrue(Found, 'Inventory appears in the correct readiness bucket.');
        end;
    end;

    local procedure VerifyStatus(Mode: Integer; LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
        Helper: Codeunit "Assembly Order Test Helper";
        Request: JsonObject;
        Response: JsonObject;
        Result: JsonObject;
        Step: JsonObject;
        Token: JsonToken;
        Steps: JsonArray;
        Notes: JsonArray;
        SavedLanguage: Integer;
        ExpectedReady: Boolean;
    begin
        Setup.DeleteAll(false);
        if Mode > 0 then begin
            Setup.Init();
            Setup.Availability := Mode = 2;
            Setup.Attributes := Mode = 3;
            Setup.Insert(false);
        end;
        ExpectedReady := Mode >= 2;
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Helper.ProcessMessage("Message Type ori"::"Help.Apps.Get", 'Bifrost Inventory', Request, Response);
        GlobalLanguage(SavedLanguage);
        Assert.AreEqual('Success', TextOf(Response, 'status'), Format(Response));
        Response.Get('result', Token);
        Result := Token.AsObject();
        Assert.AreEqual('app', TextOf(Result, 'statusSource'), 'The app answered for itself.');
        Result.Get('ready', Token);
        Assert.AreEqual(ExpectedReady, Token.AsValue().AsBoolean(), 'Readiness follows the chosen domains.');
        Assert.IsTrue(TextOf(Result, 'nextStep') <> '', 'One next action is always supplied.');
        if ExpectedReady then
            Assert.AreEqual('Help.MessageTypes.Get', TextOf(Result, 'nextMessageType'), 'Ready app suggests a registered read.');
        if not ExpectedReady then
            Assert.IsTrue(TextOf(Result, 'nextPageUrl').Contains('10076835'), 'Not ready links Inventory Setup.');
        Result.Get('setupSteps', Token);
        Steps := Token.AsArray();
        Assert.AreEqual(1, Steps.Count(), 'One company domain-selection step; optional domains are not mandatory.');
        Steps.Get(0, Token);
        Step := Token.AsObject();
        Assert.AreEqual('DOMAINS', TextOf(Step, 'code'), 'Stable step code.');
        Step.Get('completed', Token);
        Assert.AreEqual(ExpectedReady, Token.AsValue().AsBoolean(), 'The setup step matches the data.');
        Assert.IsTrue(TextOf(Step, 'pageUrl').Contains('10076835'), 'Step links the setup page.');
        if LanguageId = 1039 then
            Assert.AreEqual('Veldu birgðasviðin sem á að nota', TextOf(Step, 'name'), 'Icelandic label is translated.')
        else
            Assert.AreEqual('Choose the inventory domains to use', TextOf(Step, 'name'), 'English label is used.');
        Result.Get('notes', Token);
        Notes := Token.AsArray();
        Assert.AreEqual(1, Notes.Count(), 'One useful posting and optional-domain note.');
        Assert.AreEqual(Mode > 0, Setup.Get(), 'Status reads never create missing setup.');
        if Mode > 0 then begin
            Assert.AreEqual(Mode = 2, Setup.Availability, 'Availability switch is unchanged.');
            Assert.AreEqual(Mode = 3, Setup.Attributes, 'Attributes switch is unchanged.');
        end;
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Object.Get(Name, Token) then
            exit(Token.AsValue().AsText());
    end;
}
