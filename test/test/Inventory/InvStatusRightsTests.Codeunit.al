namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Reflection;
using System.TestLibraries.Utilities;

/// <summary>#426: Foundation asks every app for Help.Apps.Get, so this app answers for a caller with reduced rights.</summary>
codeunit 97927 "Inv Status Rights Tests ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        FullTok: Label 'BIFROST Full ori', Locked = true;
        ReadTok: Label 'BIFROST Read ori', Locked = true;
        NoReadTok: Label 'Inv Status No Read', Locked = true;
        NoExecTok: Label 'Inv Status No Exec', Locked = true;

    [Test]
    procedure FoundationFullOnly_GetsAnswers_1033()
    begin
        VerifyFoundationRole(FullTok, 1033);
    end;

    [Test]
    procedure FoundationFullOnly_GetsAnswers_1039()
    begin
        VerifyFoundationRole(FullTok, 1039);
    end;

    [Test]
    procedure FoundationReadOnly_GetsAnswers_1033()
    begin
        VerifyFoundationRole(ReadTok, 1033);
    end;

    [Test]
    procedure FoundationReadOnly_GetsAnswers_1039()
    begin
        VerifyFoundationRole(ReadTok, 1039);
    end;

    [Test]
    procedure NoSetupRead_SaysSetupCannotBeRead_1033()
    begin
        VerifyUnreadableSetup(NoReadTok, 1033);
    end;

    [Test]
    procedure NoSetupRead_SaysSetupCannotBeRead_1039()
    begin
        VerifyUnreadableSetup(NoReadTok, 1039);
    end;

    [Test]
    procedure NoGrantedExecute_AnswersByInherentRight_1033()
    begin
        VerifyUnreadableSetup(NoExecTok, 1033);
    end;

    [Test]
    procedure NoGrantedExecute_AnswersByInherentRight_1039()
    begin
        VerifyUnreadableSetup(NoExecTok, 1039);
    end;

    [Test]
    procedure StatusCodeunit_HasInherentExecute()
    var
        CodeunitMetadata: Record "CodeUnit Metadata";
    begin
        // [SCENARIO #426] The lasting guard: not every tenant enforces codeunit execute rights in a lowered test session.
        CodeunitMetadata.Get(10076957);
        Assert.AreNotEqual('', Format(CodeunitMetadata.InherentPermissions), 'InherentPermissions = X is missing.');
        Assert.AreNotEqual('', Format(CodeunitMetadata.InherentEntitlements), 'InherentEntitlements = X is missing.');
    end;

    /// <summary>AC1: a Foundation role set, without a set of this app, asks about this app and about Foundation.</summary>
    local procedure VerifyFoundationRole(RoleId: Code[20]; LanguageId: Integer)
    var
        Own: JsonObject;
        Other: JsonObject;
        Token: JsonToken;
    begin
        InsertReadySetup();
        StartCaller(RoleId);
        Own := Ask('Bifrost Inventory', LanguageId);
        Other := Ask('Bifrost Foundation', LanguageId);
        StopCaller();
        Own := ResultOf(Own);
        Other := ResultOf(Other);

        Assert.AreEqual('app', TextOf(Own, 'statusSource'), 'This app answers for itself.');
        Own.Get('ready', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'The readable setup decides the answer.');
        // Foundation omits nextMessageType for a role that cannot run that type, so only the step text is compared.
        Assert.IsTrue(TextOf(Own, 'nextStep').Contains('Help.MessageTypes.Get'), 'The next step of a ready app.');
        Assert.AreEqual('assistedSetup', TextOf(Other, 'statusSource'), 'This app does not answer for Foundation.');
    end;

    /// <summary>AC2: the caller cannot read Inventory Setup. The setup is ready, so a read would change the answer.</summary>
    local procedure VerifyUnreadableSetup(RoleId: Code[20]; LanguageId: Integer)
    var
        Setup: Record "Inventory Setup ori";
        Own: JsonObject;
        Other: JsonObject;
        Token: JsonToken;
        CouldRead: Boolean;
    begin
        InsertReadySetup();
        StartCaller(RoleId);
        CouldRead := Setup.ReadPermission();
        Own := Ask('Bifrost Inventory', LanguageId);
        Other := Ask('Bifrost Foundation', LanguageId);
        StopCaller();
        Own := ResultOf(Own);
        Other := ResultOf(Other);

        Assert.IsFalse(CouldRead, 'The caller of this test must not read Inventory Setup.');
        Assert.AreEqual('app', TextOf(Own, 'statusSource'), 'This app answers for itself.');
        Own.Get('ready', Token);
        Assert.IsFalse(Token.AsValue().AsBoolean(), 'An unreadable setup is not reported ready.');
        if LanguageId = 1039 then
            Assert.AreEqual('Ekki er hægt að lesa Uppsetningu birgða. Kerfisstjóri getur úthlutað heimildasafninu BIFROST Read ori.', TextOf(Own, 'nextStep'), 'Icelandic next step.')
        else
            Assert.AreEqual('Inventory Setup cannot be read. An administrator can assign the BIFROST Read ori permission set.', TextOf(Own, 'nextStep'), 'English next step.');
        Assert.AreEqual('', TextOf(Own, 'nextPageUrl'), 'No page the caller cannot use.');
        Assert.AreEqual('', TextOf(Own, 'nextMessageType'), 'No message type is suggested.');
        if Own.Get('setupSteps', Token) then
            Assert.AreEqual(0, Token.AsArray().Count(), 'The state of the domains is unknown.');
        Own.Get('notes', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'The note about domains stays.');
        Assert.AreEqual('assistedSetup', TextOf(Other, 'statusSource'), 'This app does not answer for Foundation.');
    end;

    local procedure InsertReadySetup()
    var
        Setup: Record "Inventory Setup ori";
    begin
        LowerPermissions.SetOutsideO365Scope();
        Setup.DeleteAll(false);
        Setup.Init();
        Setup.Availability := true;
        Setup.Insert(false);
    end;

    local procedure StartCaller(RoleId: Code[20])
    begin
        LoadMessagePipeline();
        Commit();
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetExactPermissionSet(RoleId);
        // The rights the test runner itself needs, without any object of this app.
        LowerPermissions.AddPermissionSet('Test Runner - Exec');
    end;

    // A lowered test session refuses Foundation codeunits that are not loaded yet, before this app is reached. One other
    // type is run first. It does not raise OnGetAppStatus, so the status codeunit of this app is not loaded by it.
    local procedure LoadMessagePipeline()
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
    begin
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(
            "Message Type ori"::"Help.Implementation.Get", "Message Version ori"::"1.0", 'Help.Implementation.Get', '', '',
            RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ResponseContentType, ResponseTime);
    end;

    local procedure StopCaller()
    begin
        LowerPermissions.StopLoggingNAVPermissions();
        LowerPermissions.SetOutsideO365Scope();
    end;

    // Calls the Dispatcher of Foundation directly: the role sets give no execute right on the helpers of this test app.
    local procedure Ask(AppName: Text[250]; LanguageId: Integer) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
        ResponseText: Text;
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(
            "Message Type ori"::"Help.Apps.Get", "Message Version ori"::"1.0", AppName, '', '', RequestContent,
            EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        GlobalLanguage(SavedLanguage);
        ResponseContent.GetSubText(ResponseText, 1);
        Response.ReadFrom(ResponseText);
    end;

    // Asserts run after the caller is left: the role sets give no execute right on Library Assert.
    local procedure ResultOf(Response: JsonObject): JsonObject
    var
        Token: JsonToken;
    begin
        Assert.AreEqual('Success', TextOf(Response, 'status'), Format(Response));
        Response.Get('result', Token);
        exit(Token.AsObject());
    end;

    local procedure TextOf(Object: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if Object.Get(Name, Token) then
            exit(Token.AsValue().AsText());
    end;
}
