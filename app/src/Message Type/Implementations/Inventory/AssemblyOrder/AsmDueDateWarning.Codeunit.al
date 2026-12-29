namespace Origo.Bifrost.Inventory;

using Microsoft.Assembly.Document;

/// <summary>
/// Replaces the message box Business Central shows when a component line is due before the work date
/// with a text in the answer. Bind this manual subscriber only around the calls that build the lines.
/// </summary>
codeunit 10076959 "Asm. Due Date Warning ori"
{
    Access = Internal;
    EventSubscriberInstance = Manual;

    var
        LineDueDate: Date;

    /// <summary>
    /// Adds the field warnings: one text when Business Central reported an early due date while this instance was bound, otherwise an empty array.
    /// </summary>
    /// <param name="ResponseJson">The answer that receives the field.</param>
    internal procedure AddWarnings(var ResponseJson: JsonObject)
    var
        Warnings: JsonArray;
        DueDateBeforeWorkDateMsg: Label 'The due date %1 is before the work date %2 on one or more component lines.', Comment = '%1 = due date of the component line, %2 = work date, both as YYYY-MM-DD; is-IS=Eindaginn %1 er á undan vinnudagsetningunni %2 í einni eða fleiri íhlutalínum.';
    begin
        if LineDueDate <> 0D then
            Warnings.Add(StrSubstNo(DueDateBeforeWorkDateMsg, Format(LineDueDate, 0, 9), Format(WorkDate(), 0, 9)));
        ResponseJson.Add('warnings', Warnings);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Assembly Line Management", OnBeforeShowDueDateBeforeWorkDateMsg, '', false, false)]
    local procedure KeepDueDateForAnswer(ActualLineDueDate: Date; var IsHandled: Boolean)
    begin
        LineDueDate := ActualLineDueDate;
        IsHandled := true;
    end;
}
