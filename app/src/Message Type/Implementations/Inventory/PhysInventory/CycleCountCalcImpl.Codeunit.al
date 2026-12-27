namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Journal;
using Origo.Bifrost;

/// <summary>Calculates a cycle counting journal: items and stockkeeping units due by their counting period are filled into an empty physical-inventory journal with native report 790.</summary>
codeunit 10076970 "Cycle Count Calc Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        DescriptionLbl: Label 'Calculates a cycle counting journal: fills an empty physical inventory journal with the items and stockkeeping units that are due by their counting period.', Comment = 'is-IS=Reiknar talningarbók fyrir viðvarandi talningu: fyllir tóma talningarbók með vörum og birgðageymslueiningum sem eru á tíma samkvæmt talningartímabili. (reikna talningartímabil, rúllandi talning).';
        SelectionLbl: Label 'Identify one existing nonrecurring Phys. Inventory journal batch using templateName/batchName or subject TEMPLATE|BATCH or SystemId. All supplied selectors must agree.', Comment = 'is-IS=Veldu eina fyrirliggjandi bókarkeyrslu af gerðinni Phys. Inventory sem er ekki ítrekunarbók, með templateName/batchName eða subject TEMPLATE|BATCH eða SystemId. Öll auðkenni verða að vísa á sömu keyrslu.';
        KeywordsLbl: Label 'cycle count, counting period, calculate counting period, continuous stocktaking, count journal', Comment = 'is-IS=viðvarandi talning, talningartímabil, reikna talningartímabil, rúllandi talning, talningarbók';
        OverviewLbl: Label 'Fills an empty Phys. Inventory journal batch with one line per item or stockkeeping unit that is due for counting by its counting period, using the Calculate Counting Period logic; nothing is posted. postingDate and documentNo are required.', Comment = 'is-IS=Fyllir tóma bókarkeyrslu af gerðinni Phys. Inventory (talningarbók) með línum fyrir hverja vöru eða birgðageymslueiningu sem er á tíma samkvæmt talningartímabili með rökfræði aðgerðarinnar Reikna talningartímabil; ekkert er bókað. postingDate og documentNo eru nauðsynleg.';

    /// <summary>Checks the company domain and the native permissions required by this operation.</summary>
    procedure IsEnabled(): Boolean
    var
        Gate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(Gate.IsEnabled("Inventory Domain ori"::PhysInventory, Database::"Item Journal Line", true, false));
    end;

    /// <summary>Returns the batch selection table.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Item Journal Batch");
    end;

    /// <summary>Physical inventory requests use inbound dispatch.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit("Msg Direction ori"::Inbound);
    end;
    /// <summary>Preserves native permissions, company and license checks.</summary>
    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        FailureJournal: Codeunit "Inventory Native Journal ori";
        Gate: Codeunit "Inventory Domain Gate ori";
        Process: Codeunit "Inventory Write Process ori";
    begin
        if not FailureJournal.AssertJournalWritePermission(Argument) then
            exit;
        if not Gate.AssertEnabled(Argument, "Inventory Domain ori"::PhysInventory, Database::"Item Journal Line", true, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        Process.SetOperation('CycleCount');
        if Argument."Omit Commit" then
            Process.Run(Argument)
        else
            if not Process.Run(Argument) then
                FailureJournal.RespondWithFailure(Argument);
    end;



    /// <summary>Describes native journal behavior.</summary>
    procedure GetDescription(): Text[250]
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Describes native journal behavior.</summary>
    procedure GetSelectionDescription(): Text
    begin
        exit(SelectionLbl);
    end;

    /// <summary>Describes native journal behavior.</summary>
    procedure GetKeywords(): Text
    begin
        exit(KeywordsLbl);
    end;

    /// <summary>Returns the envelope chapter of the contract.</summary>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Clear(Envelope);
        Envelope.ReadFrom('{"subject":{"use":"optional","forms":["TEMPLATE|BATCH","systemId"],"description":"Identifies the journal batch as TEMPLATE|BATCH, or as the SystemId of the Item Journal Batch. Without a subject, send templateName and batchName in data. Every selector that is sent must name the same batch."},"dataRequired":true,"version":"1.0","contentType":"text/json"}');
        exit(true);
    end;

    /// <summary>Returns the target chapter of the contract.</summary>
    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Target);
        Target.Add(ContractMgt.TargetEntry('subject', 'TEMPLATE|BATCH', 'The journal template name and the batch name, each at most 10 characters, separated by a vertical bar. The template must be a Phys. Inventory template that is not recurring.'));
        Target.Add(ContractMgt.TargetEntry('subject', 'guid', 'The SystemId of the Item Journal Batch.'));
        Target.Add(ContractMgt.TargetEntry('data.templateName, data.batchName', 'journal template and batch name', 'The template and the batch together. data.journalTemplateName and data.journalBatchName are accepted as aliases.'));
        exit(true);
    end;

    /// <summary>Returns the parameters chapter of the contract.</summary>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Parameter: JsonObject;
    begin
        Clear(Parameters);
        Parameters.Add(ContractMgt.Parameter('templateName', 'string', false, 'Name of an existing Phys. Inventory journal template that is not recurring, at most 10 characters. Send it with batchName unless subject identifies the batch.'));
        Parameters.Add(ContractMgt.Parameter('batchName', 'string', false, 'Name of an existing journal batch of that template, at most 10 characters. Every selector that is sent must name the same batch.'));
        Parameters.Add(ContractMgt.Parameter('journalTemplateName', 'string', false, 'Alias of templateName. A value that differs from templateName, ignoring case, is refused.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', false, 'Alias of batchName. A value that differs from batchName, ignoring case, is refused.'));
        Parameter := ContractMgt.Parameter('postingDate', 'string', true, 'Posting date written to every calculated journal line, YYYY-MM-DD.');
        Parameter.Add('format', 'YYYY-MM-DD');
        Parameters.Add(Parameter);
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', true, 'Document number written to every calculated journal line, at most 20 characters.'));
        Parameters.Add(ContractMgt.Parameter('itemNo', 'string', false, 'Item number filter, a Business Central filter expression of at most 2048 characters such as 1000..1999. Every item it matches must have a counting period (itself or on a stockkeeping unit), otherwise the call is refused. Omit it to include every item that is due.'));
        Parameters.Add(ContractMgt.Parameter('locationCode', 'string', false, 'Location filter for the calculation and for the stockkeeping units that are checked, a filter expression of at most 2048 characters.'));
        Parameters.Add(ContractMgt.Parameter('variantCode', 'string', false, 'Variant filter for the calculation and for the stockkeeping units that are checked, a filter expression of at most 2048 characters.'));
        Parameter := ContractMgt.Parameter('itemsNotOnInventory', 'boolean', false, 'Include due items and stockkeeping units with zero inventory. Default false.');
        Parameter.Add('default', false);
        Parameters.Add(Parameter);
        exit(true);
    end;

    /// <summary>Returns the response chapter of the contract.</summary>
    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Fields: JsonArray;
    begin
        Clear(Response);
        Response.Add('contentType', 'text/json');
        Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the calculation ran.'));
        Fields.Add(ContractMgt.ResponseField('templateName', 'string', 'The journal template of the selected batch.'));
        Fields.Add(ContractMgt.ResponseField('batchName', 'string', 'The selected journal batch.'));
        Fields.Add(ContractMgt.ResponseField('itemsCalculated', 'integer', 'Number of due items and stockkeeping units that were calculated; 0 when nothing was due.'));
        Fields.Add(ContractMgt.ResponseField('linesCreated', 'integer', 'Number of lines the batch has after the calculation; 0 when nothing was due or no due item had stock.'));
        Fields.Add(ContractMgt.ResponseField('posted', 'boolean', 'Always false: the journal is not posted.'));
        Response.Add('fields', Fields);
        exit(true);
    end;

    /// <summary>Returns the errors chapter of the contract.</summary>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ContractParts: Codeunit "Inventory Contract Parts ori";
        ReadResLbl: Label 'The caller has no read permission on the Reservation Entry table.', Comment = 'is-IS=Notandinn hefur ekki lesheimild á töfluna Reservation Entry.';
        ReadSpecLbl: Label 'The caller has no read permission on the Tracking Specification table.', Comment = 'is-IS=Notandinn hefur ekki lesheimild á töfluna Tracking Specification.';
        JournalWriteLbl: Label 'The caller has no write permission on the Item Journal Line table.', Comment = 'is-IS=Notandinn hefur ekki skrifheimild á töfluna Item Journal Line.';
        SafetyReadLbl: Label 'The batch holds only the blank placeholder line that BC leaves after posting, and the safety check for item tracking links cannot be verified. Nothing was written or deleted.', Comment = 'is-IS=Keyrslan geymir aðeins tómu stoðlínuna sem BC skilur eftir við bókun og ekki er hægt að staðfesta öryggisathugun á rakningartengingum. Ekkert var skrifað eða eytt.';
        ResNextLbl: Label 'Ask an administrator for read access to Reservation Entry.', Comment = 'is-IS=Biddu kerfisstjóra um lesheimild á Reservation Entry.';
        SpecNextLbl: Label 'Ask an administrator for read access to Tracking Specification.', Comment = 'is-IS=Biddu kerfisstjóra um lesheimild á Tracking Specification.';
        WriteContextLbl: Label 'The caller lacks the existing journal write permission. Nothing was written or deleted.', Comment = 'is-IS=Kallandi hefur ekki þá skrifheimild í bók sem fyrir var áskilin. Ekkert var skrifað eða eytt.';
        WriteNextLbl: Label 'Ask an administrator for insert, modify and delete access to Item Journal Line.', Comment = 'is-IS=Biddu kerfisstjóra um stofnunar-, breytinga- og eyðingarheimild á Item Journal Line.';
    begin
        Clear(Errors);
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'The selected journal batch does not exist.', 'Check templateName and batchName or send the SystemId of an existing physical inventory batch.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'postingDate is absent, null or empty.', 'Send postingDate as YYYY-MM-DD.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'postingDate is not a date in YYYY-MM-DD form, or itemsNotOnInventory is not a JSON boolean.', 'Correct the value as the answer indicates.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'The Physical Inventory domain is turned off for this company in Inventory Setup.', 'Turn the domain on from the Inventory Setup page.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, JournalWriteLbl, 'Ask an administrator for a permission set that grants it, for example the Bifrost "Full Access" permission set.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ReadResLbl, SafetyReadLbl, ResNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ReadSpecLbl, SafetyReadLbl, SpecNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, JournalWriteLbl, WriteContextLbl, WriteNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Item %1 has no counting period.', 'itemNo names an item that has no Phys. Invt. Counting Period code on the item or on any of its stockkeeping units.', 'Assign a counting period to the item or remove it from the itemNo filter.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, 'No item matches the itemNo filter %1.', 'The itemNo filter matches no item.', 'Check the itemNo filter or omit it to calculate every item that is due.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, 'Calculate requires an empty physical inventory batch.', 'The batch already has lines.', 'Use an empty batch, or work on the existing lines with Inventory.PhysInventory.RecordCount.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'Parameter documentNo must be nonempty text of at most 20 characters.', 'documentNo is absent, empty, not text or longer than 20 characters.', 'Send a document number of at most 20 characters.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Unsupported journal parameter %1.', 'A key is sent that this type does not read.', 'Remove the key; only the batch selectors and the declared parameters are accepted.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'Identify one existing journal batch using templateName and batchName or subject TEMPLATE|BATCH or SystemId.', 'No batch is identified, the selectors name different batches, the subject is neither TEMPLATE|BATCH nor a SystemId, its template is not a Phys. Inventory template or is recurring.', 'Identify one existing batch of a non-recurring Phys. Inventory template with consistent selectors.'));
        ContractParts.AddUnknownParameterError(Errors);
        exit(true);
    end;

    /// <summary>Returns the effect chapter of the contract.</summary>
    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Clear(Effect);
        Effect.Add('effect', 'write');
        Effect.Add('changes', 'Inserts lines for the items and stockkeeping units that are due for counting into the empty Phys. Inventory journal batch, with the calculated quantity, the posting date, the document number and the counting period code and type (Item or SKU, as native Calculate Counting Period does, so posting writes them to the physical inventory ledger), and advances their Last Counting Period Update and next counting dates natively. Nothing is posted and no ledger entry is created. The lines are committed with the answer; under Omit Commit the caller''s transaction commits instead.');
        Effect.Add('idempotent', false);
        Effect.Add('permissionSet', 'BIFROST Full ori');
        Effect.Add('writes', true);
        Effect.Add('posts', false);
        Effect.Add('rollback', false);
        exit(true);
    end;

    /// <summary>Returns the metering chapter of the contract.</summary>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    /// <summary>Returns the related chapter of the contract.</summary>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Related);
        Related.Add(ContractMgt.RelatedEntry('Inventory.PhysInventory.RecordCount', 'Use it to enter the counted quantities on the lines this call created.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.PhysInventory.Check', 'Use it to find line problems before posting the count.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.PhysInventory.PreviewPost', 'Use it to see the entries a posting would create without keeping them.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.PhysInventory.Post', 'Use it to post the counted lines to the ledger.'));
        exit(true);
    end;

    /// <summary>Returns the workflow chapter of the contract.</summary>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Clear(Workflow);
        Steps.Add(ContractMgt.WorkflowStep('Inventory.CycleCount.Calculate', 'Fill the empty journal batch with the items that are due for counting.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.PhysInventory.RecordCount', 'Enter the counted quantity on each line.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.PhysInventory.Check', 'Find line problems before posting.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.PhysInventory.Post', 'Post the count; the adjustments are written to the ledger.'));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    /// <summary>Returns the examples chapter of the contract.</summary>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Examples);
        Examples.Add(ContractMgt.Example(
            'Calculate the cycle counting journal of item 1000 into an empty batch',
            '{"type":"Inventory.CycleCount.Calculate","subject":"PHYS. INV.|DEFAULT","data":{"postingDate":"2026-10-14","documentNo":"CYCLE-001","itemNo":"1000"}}',
            '{"status":"Success","templateName":"PHYS. INV.","batchName":"DEFAULT","itemsCalculated":1,"linesCreated":1,"posted":false}'));
        exit(true);
    end;

    /// <summary>Returns the overview chapter of the contract.</summary>
    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    /// <summary>Returns the notes chapter of the contract.</summary>
    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'Calculates a cycle counting journal into one empty batch: every item (or stockkeeping unit that has its own counting period) with a Phys. Invt. Counting Period code whose Next Counting Start Date is on or before postingDate is calculated with the native Calculate Inventory function, and its Last Counting Period Update and next counting dates are then advanced by the native counting period logic, so a repeat call does not select it again. Items without a due date are skipped. A batch that holds only the blank placeholder line BC leaves after posting (blank Item No., zero quantities and costs, no lot, serial or package number, no Reservation Entry or Tracking Specification link) counts as empty: the placeholder is deleted in the same transaction before the calculation, and linesCreated counts only the generated lines. Any other line, including a blank line with a quantity or an item tracking link, is still refused with PreconditionFailed. A placeholder-only batch requires Reservation Entry read and Tracking Specification read; otherwise PermissionDenied is returned before any write. An empty batch avoids these additional tracking-read checks. Every batch still requires the existing Item Journal Line write permission, including insert, modify and delete. itemNo, locationCode and variantCode are Business Central filter expressions of at most 2048 characters. When itemNo is sent, every matching item must have a counting period on the item or on a stockkeeping unit, otherwise the call is refused with PreconditionFailed and nothing is written. Nothing is posted and no ledger entry is created; posting stays with Inventory.PhysInventory.Post. The batch must already exist, belong to a Phys. Inventory template that is not recurring, and contain no lines other than verified placeholders. postingDate (YYYY-MM-DD) and documentNo (at most 20 characters) are required and written to every line. itemsNotOnInventory defaults to false. itemsCalculated is the number of due items and stockkeeping units; linesCreated is the number of lines the batch has afterwards and can be 0. Any key that is not declared is refused. The lines are committed with the answer; under Omit Commit the caller''s transaction commits instead. A failure rolls back the lines already created. The Physical Inventory domain must be turned on in Inventory Setup and the caller needs write permission on the Item Journal Line table.', Comment = 'is-IS=Reiknar viðvarandi talningu í fyrirliggjandi talningarbókarkeyrslu sem er ekki ítrekunarbók. Vörur og birgðahaldseiningar með talningartímabil og upphafsdag næstu talningar á eða fyrir postingDate eru valdar. Innbyggð aðgerð reiknar talningu og uppfærir talningardagsetningar; endurtekið kall velur þær því ekki aftur. Vörum án gjaldfallinnar talningar er sleppt. Keyrsla sem geymir aðeins tómu stoðlínuna sem BC skilur eftir við bókun (autt vörunúmer, núll í magni og kostnaði, ekkert lotu-, rað- eða pakkanúmer, engin tenging við Reservation Entry eða Tracking Specification) telst tóm: stoðlínunni er eytt í sömu færslu fyrir útreikning og linesCreated telur aðeins stofnaðar línur. Öllum öðrum línum, þar á meðal tómri línu með magni eða rakningartengingu, er hafnað með PreconditionFailed. Keyrsla með aðeins stoðlínu krefst lesheimilda á Reservation Entry og Tracking Specification; annars er PermissionDenied skilað áður en nokkuð er skrifað. Tóm keyrsla sleppur við þessar viðbótarathuganir á rakningarlesheimildum. Allar keyrslur krefjast enn skrifheimildar á Item Journal Line, þar með talið stofnunar, breytinga og eyðingar. itemNo, locationCode og variantCode eru BC-síur, mest 2048 stafir. Ef itemNo er sent verður hver samsvarandi vara að hafa talningartímabil á vöru eða birgðahaldseiningu; annars er PreconditionFailed skilað án breytinga. Ekkert er bókað og engar fjárhagsfærslur eru stofnaðar; bókun fer fram með Inventory.PhysInventory.Post. postingDate (YYYY-MM-DD) og documentNo (mest 20 stafir) eru áskilin og skrifuð í hverja línu. itemsNotOnInventory er sjálfgefið false. itemsCalculated telur valdar vörur og birgðahaldseiningar; linesCreated telur stofnaðar línur og getur verið 0. Óþekktum færibreytum er hafnað. Línur eru vistaðar með svari; með Omit Commit ræður færsla kallanda vistun. Villa afturkallar breytingar. Birgðatalningarsviðið þarf að vera virkt fyrir uppgötvun og kallandi þarf skrifheimild á Item Journal Line.';
    begin
        Notes := NotesLbl;
        exit(true);
    end;
}
