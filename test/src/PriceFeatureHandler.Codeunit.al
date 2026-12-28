namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Pricing.Calculation;
using Microsoft.Pricing.PriceList;

/// <summary>
/// Answers for the feature "New sales pricing experience" in tests (#392). The feature is one way, so no test turns it on.
/// Bind one instance per test codeunit and set the answer in each test.
/// </summary>
codeunit 97923 "Price Feature Handler ori"
{
    EventSubscriberInstance = Manual;

    var
        FailedRead: Boolean;
        FeatureEnabled: Boolean;
        FailedReadErr: Label 'The feature status could not be read.', Locked = true;

    /// <summary>Sets the answer and clears a failed read from an earlier test.</summary>
    /// <param name="NewEnabled">True when price lists are in use.</param>
    procedure SetEnabled(NewEnabled: Boolean)
    begin
        FeatureEnabled := NewEnabled;
        FailedRead := false;
    end;

    /// <summary>Makes the next feature reads fail.</summary>
    procedure SetFailedRead()
    begin
        FailedRead := true;
    end;

    /// <summary>Returns the text of the failed read.</summary>
    procedure GetFailedReadText(): Text
    begin
        exit(FailedReadErr);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price Calculation Mgt.", OnIsExtendedPriceCalculationEnabled, '', false, false)]
    local procedure AnswerForFeature(var Result: Boolean)
    begin
        if FailedRead then
            Error(FailedReadErr);
        Result := FeatureEnabled;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Price Calculation Mgt.", OnGetHandlerOnAfterFindSetup, '', false, false)]
    local procedure UsePriceLists(var Result: Boolean; var PriceCalculationSetup: Record "Price Calculation Setup")
    begin
        // A company without price calculation setup still reads price lists when the feature is on.
        if FeatureEnabled and not Result then
            PriceCalculationSetup.Implementation := PriceCalculationSetup.Implementation::"Business Central (Version 16.0)";
    end;
}
