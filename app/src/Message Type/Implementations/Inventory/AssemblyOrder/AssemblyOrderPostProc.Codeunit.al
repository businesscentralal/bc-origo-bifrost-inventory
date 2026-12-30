namespace Origo.Bifrost.Inventory;

using Microsoft.Assembly.Document;
using Microsoft.Assembly.Posting;

/// <summary>
/// Isolated write for Inventory.AssemblyOrder.Post, run through Codeunit.Run so that a refused or failed
/// posting also rolls back the quantity to assemble, the posting date, the posting number and the release
/// that Business Central stores on the order before it posts.
/// </summary>
codeunit 10076958 "Assembly Order Post Proc ori"
{
    Access = Internal;
    TableNo = "Assembly Header";

    var
        NewPostingDate: Date;
        NewQuantityToAssemble: Decimal;

    trigger OnRun()
    begin
        PostInOneTransaction(Rec);
    end;

    /// <summary>Sets the optional request values. A blank date or a quantity of 0 was not sent and keeps the value on the order.</summary>
    /// <param name="PostingDate">Posting date that replaces the date on the order.</param>
    /// <param name="QuantityToAssemble">Quantity to assemble in this posting, or 0 when it was not sent. A sent quantity of 0 or below is refused before this.</param>
    procedure Configure(PostingDate: Date; QuantityToAssemble: Decimal)
    begin
        NewPostingDate := PostingDate;
        NewQuantityToAssemble := QuantityToAssemble;
    end;

    /// <summary>Changes and posts the order. A commit on the way would keep a part of a posting that fails later, so commits are ignored here.</summary>
    [CommitBehavior(CommitBehavior::Ignore)]
    local procedure PostInOneTransaction(var AssemblyHeader: Record "Assembly Header")
    var
        AssemblyPost: Codeunit "Assembly-Post";
    begin
        if NewQuantityToAssemble > 0 then begin
            AssemblyHeader.SetHideValidationDialog(true);
            AssemblyHeader.Validate("Quantity to Assemble", NewQuantityToAssemble);
            AssemblyHeader.Modify(true);
        end;
        if NewPostingDate <> 0D then
            AssemblyPost.SetPostingDate(true, NewPostingDate);
        AssemblyPost.SetSuppressCommit(true);
        AssemblyPost.Run(AssemblyHeader);
    end;
}
