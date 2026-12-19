<?php

declare(strict_types=1);

namespace Acme\Payments;

use Monolog\Logger;
use Monolog\Handler\StreamHandler;
use Ramsey\Uuid\Uuid;

final class PaymentService
{
    private Logger $logger;

    public function __construct()
    {
        $this->logger = new Logger('payments');
        $this->logger->pushHandler(new StreamHandler('php://stdout'));
    }

    public function charge(float $amount, string $currency): string
    {
        $transactionId = Uuid::uuid4()->toString();
        $this->logger->info('Charge created', [
            'transaction_id' => $transactionId,
            'amount' => $amount,
            'currency' => $currency,
        ]);

        return $transactionId;
    }
}
