// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import {Test} from "forge-std/Test.sol";
import {DemosVoteSecurise} from "../src/DemosVote_Securise.sol";
import {DemosVote_Attaquant} from "../src/DemosVote_Attaquant.sol";

contract SecuriseTest is Test {
    DemosVoteSecurise secure;
    DemosVote_Attaquant attaquant;
    address alice = address(0xA11CE);
    address bob = address(0xB0B);
    address carol = address(0xCA201);
    string constant NON_ADMIN = "Reserve a l'admin";
    event ResultatFinal(string gagnant, uint nombreVotes);

    function setUp() public {
        secure = new DemosVoteSecurise();
        attaquant = new DemosVote_Attaquant(address(secure));
        string[] memory opts = new string[](2);
        opts[0] = "Oui";
        opts[1] = "Non";
        secure.creerScrutin("Question ?", opts, 24);
    }

    // ===== The attacks from step 2 must now be rejected =====

    function test_F1_AdminBloque() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueAdmin();
        assertEq(secure.administrateur(), address(this));
    }

    function test_F2_EcraserBloque() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueEcraser();

        // even the real admin cannot overwrite a poll
        string[] memory opts = new string[](2);
        opts[0] = "A";
        opts[1] = "B";
        vm.expectRevert("Scrutin deja cree");
        secure.creerScrutin("Autre", opts, 1);
    }

    function test_F3_DoubleVoteBloque() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueDoubleVote(0);

        // even the real admin cannot reset a voter
        secure.inscrireElecteur(alice);
        vm.prank(alice);
        secure.voter(0);
        vm.expectRevert("Deja inscrit");
        secure.inscrireElecteur(alice);
        assertEq(secure.obtenirResultat(0), 1);
    }

    function test_F3_FantomesBloques() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueFantomes(1, 5);
        assertEq(secure.totalVotes(), 0);
    }

    function test_F4_DesinscrireBloque() public {
        secure.inscrireElecteur(alice);
        vm.prank(alice);
        secure.voter(0);

        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueDesinscrire(alice);

        vm.expectRevert("A deja vote");
        secure.desinscrireElecteur(alice);
    }

    function test_F5_ProlongerBloque() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueProlonger();

        vm.warp(block.timestamp + 48 hours);
        vm.expectRevert("Vote deja termine");
        secure.prolongerVote(5);
    }

    function test_F6_ClotureAnticipeeBloquee() public {
        vm.expectRevert("Pas encore termine");
        attaquant.attaqueCloture();
    }

    function test_F7_AnnulerBloque() public {
        vm.expectRevert(bytes(NON_ADMIN));
        attaquant.attaqueAnnuler();

        secure.inscrireElecteur(alice);
        vm.prank(alice);
        secure.voter(0);
        vm.expectRevert("Annulation impossible");
        secure.annulerScrutin();
    }

    // ===== Legitimate behaviour must still work =====

    function test_Legit_FluxComplet() public {
        secure.inscrireElecteur(alice);
        secure.inscrireElecteur(bob);
        secure.inscrireElecteur(carol);

        vm.prank(alice);
        secure.voter(0);
        vm.prank(bob);
        secure.voter(1);
        vm.prank(carol);
        secure.voter(0);

        assertEq(secure.obtenirResultat(0), 2);
        assertEq(secure.obtenirResultat(1), 1);
        assertEq(secure.totalVotes(), 3);

        vm.warp(block.timestamp + 25 hours);
        vm.expectEmit(false, false, false, true);
        emit ResultatFinal("Oui", 2);
        secure.cloturerScrutin();

        vm.expectRevert("Deja cloture");
        secure.cloturerScrutin();
    }

    function test_Legit_UnSeulVoteParElecteur() public {
        secure.inscrireElecteur(alice);
        vm.prank(alice);
        secure.voter(0);
        vm.prank(alice);
        vm.expectRevert("A deja vote");
        secure.voter(1);
    }

    function test_Legit_NonInscritNePeutPasVoter() public {
        vm.prank(bob);
        vm.expectRevert("Non inscrit");
        secure.voter(0);
    }

    function test_Legit_ScrutinSeFermeALaDate() public {
        secure.inscrireElecteur(alice);
        vm.warp(block.timestamp + 24 hours + 1);
        vm.prank(alice);
        vm.expectRevert("Vote ferme");
        secure.voter(0);
    }

    function test_Legit_Egalite() public {
        secure.inscrireElecteur(alice);
        secure.inscrireElecteur(bob);
        vm.prank(alice);
        secure.voter(0);
        vm.prank(bob);
        secure.voter(1);
        vm.warp(block.timestamp + 25 hours);
        vm.expectEmit(false, false, false, true);
        emit ResultatFinal("Egalite", 1);
        secure.cloturerScrutin();
    }

    function test_Legit_AucunVote() public {
        vm.warp(block.timestamp + 25 hours);
        vm.expectEmit(false, false, false, true);
        emit ResultatFinal("Aucun vote", 0);
        secure.cloturerScrutin();
    }

    function test_Legit_AdminPeutProlongerAvantLaFin() public {
        secure.prolongerVote(2);
        (, , uint fin, , ) = secure.scrutin();
        assertEq(fin, block.timestamp + 26 hours);
    }

    function test_Legit_AdminPeutAnnulerSansVote() public {
        secure.annulerScrutin();
        assertTrue(secure.annule());
    }

    function test_Legit_TransfertAdminEnDeuxEtapes() public {
        secure.modifierAdministrateur(alice);
        assertEq(secure.administrateur(), address(this)); // not changed yet

        vm.prank(bob);
        vm.expectRevert("Non propose");
        secure.accepterAdministrateur();

        vm.prank(alice);
        secure.accepterAdministrateur();
        assertEq(secure.administrateur(), alice);
    }
}
